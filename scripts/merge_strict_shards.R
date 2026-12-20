#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Usage: merge_strict_shards.R <gpt-6-luna|gpt-6-sol>", call. = FALSE)
model <- args[[1L]]
if (!model %in% c("gpt-6-luna", "gpt-6-sol")) stop("Unsupported model: ", model, call. = FALSE)

dir <- prompt_ablation_model_dir("strict-output", model)
main_checkpoint <- file.path(dir, "checkpoint.jsonl")
backup <- file.path(dir, "checkpoint.calibration-backup.jsonl")
shard_dir <- file.path(dir, "shards")
matrix <- revision_strict_matrix(model, "full")
calibration <- revision_strict_matrix(model, "calibration")
backup_records <- read_pilot_checkpoint(backup)
if (length(backup_records) != 360L || !all(vapply(backup_records, checkpoint_record_completed, logical(1)))) {
  stop("Calibration backup must contain exactly 360 completed records: ", model, call. = FALSE)
}
backup_ids <- vapply(backup_records, function(record) as.character(record$request_id), character(1))
if (anyDuplicated(backup_ids) || !setequal(backup_ids, calibration$request_id)) {
  stop("Calibration backup IDs do not match the calibration matrix: ", model, call. = FALSE)
}

assert_idle_original_main <- function() {
  info <- file.info(main_checkpoint)
  age <- as.numeric(difftime(Sys.time(), info$mtime, units = "secs"))
  if (is.na(age) || age < 30) {
    stop("Main checkpoint was written within the last 30 seconds; merge refused.", call. = FALSE)
  }
  records <- read_pilot_checkpoint(main_checkpoint)
  if (length(records) != 360L || !all(vapply(records, checkpoint_record_completed, logical(1)))) {
    stop("Main checkpoint has advanced beyond calibration; merge refused.", call. = FALSE)
  }
  ids <- vapply(records, function(record) as.character(record$request_id), character(1))
  if (anyDuplicated(ids) || !setequal(ids, backup_ids)) {
    stop("Main checkpoint differs from the calibration backup; merge refused.", call. = FALSE)
  }
  invisible(TRUE)
}

assert_idle_original_main()
shard_records <- lapply(1:4, function(shard) {
  path <- file.path(shard_dir, paste0("shard_", shard, ".jsonl"))
  records <- latest_checkpoint_records(path)
  if (length(records) != 810L) {
    stop("Expected 810 unique completed records in ", path, "; found ", length(records), call. = FALSE)
  }
  records
})
records <- c(backup_records, unlist(shard_records, recursive = FALSE))
ids <- vapply(records, function(record) as.character(record$request_id), character(1))
if (length(records) != 3600L || anyDuplicated(ids) || !setequal(ids, matrix$request_id)) {
  stop("Merged records do not form the complete unique strict-output matrix: ", model, call. = FALSE)
}
records <- records[match(matrix$request_id, ids)]
details <- hosted_smoke_details(records = records)
audit <- prompt_ablation_audit(matrix, details)
if (audit$completed != 3600L || audit$missing != 0L ||
    audit$routing_mismatches != 0L || audit$generation_mismatches != 0L) {
  stop("Pre-merge audit failed: ", paste(capture.output(print(audit)), collapse = "\n"), call. = FALSE)
}

lines <- vapply(records, function(record) {
  jsonlite::toJSON(record, auto_unbox = TRUE, null = "null", na = "null", digits = NA)
}, character(1))
temporary <- tempfile(pattern = ".checkpoint-merge-", tmpdir = dir, fileext = ".jsonl")
on.exit(unlink(temporary), add = TRUE)
connection <- file(temporary, open = "wb")
writeLines(enc2utf8(lines), connection, sep = "\n", useBytes = TRUE)
close(connection)
assert_idle_original_main()

if (.Platform$OS.type == "windows") {
  source_path <- normalizePath(temporary, winslash = "/", mustWork = TRUE)
  destination_path <- normalizePath(main_checkpoint, winslash = "/", mustWork = TRUE)
  replace_script <- tempfile(fileext = ".ps1")
  replacement_backup <- tempfile(pattern = ".checkpoint-premerge-", tmpdir = dir, fileext = ".jsonl")
  on.exit(unlink(c(replace_script, replacement_backup)), add = TRUE)
  writeLines(paste0("[System.IO.File]::Replace($env:STRICT_REPLACE_SOURCE, ",
                    "$env:STRICT_REPLACE_DESTINATION, $env:STRICT_REPLACE_BACKUP)"), replace_script)
  Sys.setenv(
    STRICT_REPLACE_SOURCE = source_path,
    STRICT_REPLACE_DESTINATION = destination_path,
    STRICT_REPLACE_BACKUP = normalizePath(replacement_backup, winslash = "\\", mustWork = FALSE)
  )
  status <- system2("powershell.exe", c(
    "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", shQuote(replace_script)
  ))
  if (status != 0L) stop("Atomic checkpoint replacement failed; original checkpoint remains in place.", call. = FALSE)
} else if (!file.rename(temporary, main_checkpoint)) {
  stop("Atomic checkpoint rename failed.", call. = FALSE)
}

final_records <- read_pilot_checkpoint(main_checkpoint)
final_details <- hosted_smoke_details(records = final_records)
final_audit <- prompt_ablation_audit(matrix, final_details)
if (length(final_records) != 3600L || length(unique(final_details$request_id)) != 3600L ||
    final_audit$completed != 3600L || final_audit$missing != 0L ||
    final_audit$routing_mismatches != 0L || final_audit$generation_mismatches != 0L) {
  stop("Post-merge verification failed: ", paste(capture.output(print(final_audit)), collapse = "\n"), call. = FALSE)
}
write.csv(final_audit, file.path(shard_dir, "merge_audit.csv"), row.names = FALSE)
cat(sprintf(paste0("MERGE_OK model=%s rows=%d unique=%d completed=%d missing=%d parse_failures=%d ",
                   "truncated=%d routing_mismatches=%d generation_mismatches=%d\n"),
            model, length(final_records), length(unique(final_details$request_id)), final_audit$completed,
            final_audit$missing, final_audit$parse_failures, final_audit$truncated,
            final_audit$routing_mismatches, final_audit$generation_mismatches), file = stderr())
