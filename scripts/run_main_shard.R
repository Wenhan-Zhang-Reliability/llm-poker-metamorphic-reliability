#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
model_id <- "k3.1-pro"
shard_index <- 1L
shard_count <- 2L
execute <- "--execute" %in% args
resume <- "--resume" %in% args
for (flag in c("--model", "--shard", "--shards")) {
  if (flag %in% args) {
    index <- match(flag, args)
    if (index == length(args)) stop(flag, " needs a value.", call. = FALSE)
    value <- args[index + 1L]
    if (flag == "--model") model_id <- value
    if (flag == "--shard") shard_index <- as.integer(value)
    if (flag == "--shards") shard_count <- as.integer(value)
  }
}
if (!model_id %in% names(hosted_api_models())) stop("Unknown hosted model.", call. = FALSE)

matrix <- read.csv("data/experiment/main_native_hosted_matrix.csv", stringsAsFactors = FALSE)
matrix <- matrix[matrix$model_id == model_id, , drop = FALSE]
calibration <- readRDS("data/experiment/main_calibration_states.rds")
calibration_ids <- vapply(calibration$states, function(state) state$id, character(1))
shard <- main_increment_shard(matrix, calibration_ids, shard_index, shard_count)
shard_dir <- file.path("data/derived/main_native", model_id, "shards", paste0("shard-", shard_index))
dir.create(shard_dir, recursive = TRUE, showWarnings = FALSE)
write_pilot_matrix(shard, file.path(shard_dir, "matrix.csv"))
checkpoint <- file.path(shard_dir, "checkpoint.jsonl")
cat("model:", model_id, "shard:", shard_index, "/", shard_count,
    "states:", length(unique(shard$state_id)), "requests:", nrow(shard), "\n")

if (execute) {
  pending <- main_pending_from_main_checkpoint(shard, file.path("data/derived/main_native", model_id, "checkpoint.jsonl"))
  result <- execute_hosted_api(pending, checkpoint, resume = resume, progress_every = 25L,
                               timeout_seconds = if (model_id == "k3.1-pro") 600 else 180)
  cat("planned:", result$n_planned, "completed:", result$n_completed,
      "errors:", result$n_errors, "aborted:", isTRUE(result$aborted), "\n")
  if (isTRUE(result$aborted)) stop("Shard aborted after consecutive API errors.", call. = FALSE)
}
if (file.exists(checkpoint)) {
  details <- hosted_smoke_details(checkpoint)
  write_csv_return(details, file.path(shard_dir, "details.csv"))
  completed <- shard[shard$request_id %in% details$request_id[details$status == "completed"], ]
  if (nrow(completed)) {
    results <- checkpoint_to_pilot_results(checkpoint, completed)
    write_pilot_results(results, file.path(shard_dir, "results.csv"))
  }
}
