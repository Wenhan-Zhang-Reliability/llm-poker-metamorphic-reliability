#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2L) stop("Usage: run_strict_shard.R <gpt-6-luna|gpt-6-sol> <1..4>", call. = FALSE)
model <- args[[1L]]
shard <- suppressWarnings(as.integer(args[[2L]]))
if (!model %in% c("gpt-6-luna", "gpt-6-sol")) stop("Unsupported model: ", model, call. = FALSE)
if (is.na(shard) || !shard %in% 1:4) stop("Shard must be an integer from 1 to 4.", call. = FALSE)

started <- proc.time()[["elapsed"]]
dir <- prompt_ablation_model_dir("strict-output", model)
main_checkpoint <- file.path(dir, "checkpoint.jsonl")
backup <- file.path(dir, "checkpoint.calibration-backup.jsonl")
main_records <- read_pilot_checkpoint(main_checkpoint)
if (length(main_records) != 360L || !all(vapply(main_records, checkpoint_record_completed, logical(1)))) {
  stop("Main checkpoint is no longer the original 360 completed calibration records: ", model, call. = FALSE)
}
if (!file.exists(backup) && !file.copy(main_checkpoint, backup, copy.mode = TRUE)) {
  stop("Could not back up calibration checkpoint: ", model, call. = FALSE)
}
backup_records <- read_pilot_checkpoint(backup)
if (length(backup_records) != 360L || !all(vapply(backup_records, checkpoint_record_completed, logical(1)))) {
  stop("Calibration backup must contain exactly 360 completed records: ", model, call. = FALSE)
}

matrix <- revision_strict_matrix(model, "full")
completed <- completed_request_ids(main_checkpoint)
if (length(completed) != 360L || !all(completed %in% matrix$request_id)) {
  stop("Main checkpoint request IDs do not match the strict-output matrix: ", model, call. = FALSE)
}
pending <- matrix[!matrix$request_id %in% completed, , drop = FALSE]
if (nrow(pending) != 3240L || length(unique(pending$state_id)) != 540L) {
  stop("Expected 3,240 requests across 540 non-calibration states: ", model, call. = FALSE)
}
states <- sort(unique(pending$state_id))
state_shard <- rep(1:4, length.out = length(states))
selected_states <- states[state_shard == shard]
rows <- pending[pending$state_id %in% selected_states, , drop = FALSE]
if (length(selected_states) != 135L || nrow(rows) != 810L || anyDuplicated(rows$request_id)) {
  stop("Shard construction failed for ", model, " shard ", shard, call. = FALSE)
}

shard_dir <- file.path(dir, "shards")
dir.create(shard_dir, recursive = TRUE, showWarnings = FALSE)
checkpoint <- file.path(shard_dir, paste0("shard_", shard, ".jsonl"))
existing <- read_pilot_checkpoint(checkpoint)
existing_ids <- vapply(existing, function(record) as.character(record$request_id), character(1))
if (length(existing_ids) && !all(existing_ids %in% rows$request_id)) {
  stop("Existing shard contains a request outside its fixed assignment: ", checkpoint, call. = FALSE)
}
cat(sprintf("SHARD_START model=%s shard=%d states=%d requests=%d existing_lines=%d resume=TRUE\n",
            model, shard, length(selected_states), nrow(rows), length(existing)), file = stderr())
result <- execute_hosted_api(rows, checkpoint, resume = TRUE, progress_every = 50L,
                             timeout_seconds = 180)
if (result$n_errors > 0L || isTRUE(result$aborted)) {
  stop("Shard execution stopped with errors; rerun the same command to resume.", call. = FALSE)
}
details <- hosted_smoke_details(checkpoint)
details <- details[details$request_id %in% rows$request_id, , drop = FALSE]
audit <- prompt_ablation_audit(rows, details)
if (audit$missing > 0L || audit$routing_mismatches > 0L || audit$generation_mismatches > 0L) {
  stop("Shard audit failed for ", model, " shard ", shard, ": ",
       paste(capture.output(print(audit)), collapse = "\n"), call. = FALSE)
}
elapsed <- proc.time()[["elapsed"]] - started
cat(sprintf(paste0("SHARD_OK model=%s shard=%d completed=%d unique=%d missing=%d ",
                   "parse_failures=%d truncated=%d routing_mismatches=%d generation_mismatches=%d elapsed_seconds=%.1f\n"),
            model, shard, audit$completed, length(unique(details$request_id)), audit$missing,
            audit$parse_failures, audit$truncated, audit$routing_mismatches,
            audit$generation_mismatches, elapsed), file = stderr())
