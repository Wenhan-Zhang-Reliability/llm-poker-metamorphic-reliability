#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

parse_args <- function(args) {
  options <- list(execute = FALSE, resume = FALSE, calibration = FALSE, worker = FALSE,
                  models = names(hosted_api_models()))
  i <- 1L
  while (i <= length(args)) {
    arg <- args[i]
    if (arg == "--execute") {
      options$execute <- TRUE
    } else if (arg == "--resume") {
      options$resume <- TRUE
    } else if (arg == "--calibration") {
      options$calibration <- TRUE
    } else if (arg == "--worker") {
      options$worker <- TRUE
    } else if (arg == "--models") {
      i <- i + 1L
      if (i > length(args)) stop("--models needs a comma-separated value.", call. = FALSE)
      options$models <- strsplit(args[i], ",", fixed = TRUE)[[1L]]
    } else {
      stop("Unknown argument: ", arg, call. = FALSE)
    }
    i <- i + 1L
  }
  unknown <- setdiff(options$models, names(hosted_api_models()))
  if (length(unknown)) stop("Unknown models: ", paste(unknown, collapse = ", "), call. = FALSE)
  options
}

options <- parse_args(commandArgs(trailingOnly = TRUE))
native <- read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
full_matrix <- hosted_native_matrix(native, options$models)
sampled <- readRDS("data/experiment/formal_sampled_states.rds")
calibration <- select_main_calibration(sampled)
calibration_ids <- vapply(calibration$states, function(state) state$id, character(1))
calibration_matrix <- full_matrix[full_matrix$state_id %in% calibration_ids, , drop = FALSE]
if (!options$worker) {
  write_pilot_matrix(full_matrix, "data/experiment/main_native_hosted_matrix.csv")
  saveRDS(calibration, "data/experiment/main_calibration_states.rds")
  write_csv_return(calibration$design, "data/experiment/main_calibration_design.csv")
  write_pilot_matrix(calibration_matrix, "data/experiment/main_native_calibration_matrix.csv")
}
matrix <- if (options$calibration) calibration_matrix else full_matrix

cat("mode:", if (options$calibration) "calibration" else "full", "\n")
cat("models:", length(unique(matrix$model_id)), "\n")
cat("states:", length(unique(matrix$state_id)), "\n")
cat("requests:", nrow(matrix), "\n")
print(aggregate(request_id ~ model_id, matrix, length), row.names = FALSE)
configs <- lapply(options$models, hosted_api_config)
max_tokens <- vapply(configs, function(config) config$request_options$max_tokens, integer(1))
if (any(max_tokens != 8192L)) stop("Hosted main protocol requires max_tokens=8192.", call. = FALSE)

if (options$execute) {
  for (model_id in options$models) {
    model_rows <- matrix[matrix$model_id == model_id, , drop = FALSE]
    model_dir <- file.path("data/derived/main_native", model_id)
    checkpoint <- file.path(model_dir, "checkpoint.jsonl")
    result <- execute_hosted_api(model_rows, checkpoint, resume = options$resume,
                                 progress_every = 25L,
                                 timeout_seconds = if (model_id == "k3.1-pro") 600 else 180)
    cat(model_id, "planned:", result$n_planned, "completed:", result$n_completed,
        "errors:", result$n_errors, "aborted:", isTRUE(result$aborted), "\n")
    if (file.exists(checkpoint)) {
      details <- hosted_smoke_details(checkpoint)
      write_csv_return(details, file.path(model_dir, "details.csv"))
      mismatches <- main_model_mismatches(details)
      if (nrow(mismatches)) {
        write_csv_return(mismatches, file.path(model_dir, "model_mismatches.csv"))
        stop("Actual model/routing mismatch for ", model_id, call. = FALSE)
      }
      completed_rows <- model_rows[model_rows$request_id %in%
                                   details$request_id[details$status == "completed"], ]
      if (nrow(completed_rows)) {
        results <- checkpoint_to_pilot_results(checkpoint, completed_rows)
        write_pilot_results(results, file.path(model_dir, "results.csv"))
      }
    }
    if (isTRUE(result$aborted)) stop("Execution aborted after consecutive API errors.", call. = FALSE)
  }
}

detail_files <- file.path("data/derived/main_native", options$models, "details.csv")
detail_files <- detail_files[file.exists(detail_files)]
if (!options$worker && length(detail_files)) {
  details <- do.call(rbind, lapply(detail_files, read.csv, stringsAsFactors = FALSE))
  usage <- main_usage_summary(details)
  write_csv_return(usage, "data/derived/main_native/usage_by_model.csv")
  print(usage[c("model_id", "n_calls", "n_completed", "n_parsed", "n_truncated",
                "n_empty", "prompt_tokens", "completion_tokens", "reported_cost")],
        row.names = FALSE)
}
