#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
model_id <- if (length(args)) args[1L] else "k3.1-pro"
shard_count <- if (length(args) >= 2L) as.integer(args[2L]) else 2L
if (!model_id %in% names(hosted_api_models())) stop("Unknown hosted model.", call. = FALSE)
model_dir <- file.path("data/derived/main_native", model_id)
main_checkpoint <- file.path(model_dir, "checkpoint.jsonl")
shard_paths <- file.path(model_dir, "shards", paste0("shard-", seq_len(shard_count)), "checkpoint.jsonl")
if (any(!file.exists(c(main_checkpoint, shard_paths)))) stop("Main or shard checkpoint is missing.", call. = FALSE)

matrix <- read.csv("data/experiment/main_native_hosted_matrix.csv", stringsAsFactors = FALSE)
matrix <- matrix[matrix$model_id == model_id, , drop = FALSE]
calibration <- readRDS("data/experiment/main_calibration_states.rds")
calibration_ids <- vapply(calibration$states, function(state) state$id, character(1))
records <- Filter(function(record) record$request$state_id %in% calibration_ids,
                  latest_checkpoint_records(main_checkpoint))
for (path in shard_paths) records <- c(records, latest_checkpoint_records(path))
ids <- vapply(records, function(record) record$request_id, character(1))
if (anyDuplicated(ids)) stop("Duplicate request IDs across calibration/shard checkpoints.", call. = FALSE)
completed_ids <- ids[vapply(records, checkpoint_record_completed, logical(1))]
missing <- setdiff(matrix$request_id, completed_ids)
if (length(missing)) stop("Shards are incomplete: ", length(missing), " requests missing.", call. = FALSE)
if (length(records) != nrow(matrix)) stop("Combined record count does not match planned matrix.", call. = FALSE)

temporary <- file.path(model_dir, "checkpoint.combined.jsonl")
unlink(temporary)
append_pilot_checkpoint(records, temporary)
backup <- file.path(model_dir, "checkpoint.pre-shard-backup.jsonl")
file.copy(main_checkpoint, backup, overwrite = TRUE)
if (!file.copy(temporary, main_checkpoint, overwrite = TRUE)) stop("Cannot install combined checkpoint.", call. = FALSE)
unlink(temporary)
loaded <- load_main_results(model_id)
write_csv_return(loaded$audit, file.path(model_dir, "final_audit.csv"))
summary <- main_metric_summary(loaded$results, "model_id")
write_csv_return(summary, file.path(model_dir, "final_summary.csv"))
cat("Combined and audited", model_id, ":", nrow(loaded$results), "results\n")
