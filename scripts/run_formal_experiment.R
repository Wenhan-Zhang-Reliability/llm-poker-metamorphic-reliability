#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

parse_formal_args <- function(args) {
  options <- list(mode = "dry-run", resume = FALSE, limit = NULL)
  i <- 1L
  while (i <= length(args)) {
    argument <- args[i]
    if (argument %in% c("-h", "--help")) {
      cat("Usage: Rscript scripts/run_formal_experiment.R [--dry-run|--execute-local|--execute-deepseek|--execute-all] [--resume] [--limit N]\n")
      quit(save = "no", status = 0L)
    } else if (argument == "--dry-run") {
      options$mode <- "dry-run"
    } else if (argument == "--execute-local") {
      options$mode <- "execute-local"
    } else if (argument == "--execute-deepseek") {
      options$mode <- "execute-deepseek"
    } else if (argument == "--execute-all") {
      options$mode <- "execute-all"
    } else if (argument == "--resume") {
      options$resume <- TRUE
    } else if (argument == "--limit") {
      i <- i + 1L
      if (i > length(args)) stop("--limit needs a value.", call. = FALSE)
      options$limit <- as.integer(args[i])
    } else if (grepl("^--limit=", argument)) {
      options$limit <- as.integer(sub("^--limit=", "", argument))
    } else {
      stop("Unknown argument: ", argument, call. = FALSE)
    }
    i <- i + 1L
  }
  if (!is.null(options$limit) && (is.na(options$limit) || options$limit < 1L)) {
    stop("--limit must be a positive integer.", call. = FALSE)
  }
  options
}

options <- parse_formal_args(commandArgs(trailingOnly = TRUE))
formal_matrix <- utils::read.csv("data/experiment/formal_matrix.csv", stringsAsFactors = FALSE)
validate_pilot_matrix(formal_matrix, expected_rows = 24000)
local_matrix <- formal_matrix[formal_matrix$model_id != "deepseek-flash", , drop = FALSE]
api_matrix <- formal_matrix[formal_matrix$model_id == "deepseek-flash", , drop = FALSE]
local_checkpoint <- "data/derived/formal/checkpoint.jsonl"
api_checkpoint <- "data/derived/formal_deepseek/checkpoint.jsonl"

if (options$mode == "dry-run") {
  local_completed <- completed_request_ids(local_checkpoint)
  api_completed <- completed_request_ids(api_checkpoint)
  has_key <- nzchar(Sys.getenv("DEEPSEEK_API_KEY")) ||
    nzchar(deepseek_windows_env("User")) || nzchar(deepseek_windows_env("Machine"))
  cat("mode: dry-run\n")
  cat("states:", length(unique(formal_matrix$state_id)), "\n")
  cat("models:", length(unique(formal_matrix$model_id)), "\n")
  cat("requests:", nrow(formal_matrix), "\n")
  cat("local requests:", nrow(local_matrix), " completed:", length(intersect(local_matrix$request_id, local_completed)), "\n")
  cat("deepseek requests:", nrow(api_matrix), " completed:", length(intersect(api_matrix$request_id, api_completed)), "\n")
  cat("DEEPSEEK_API_KEY:", if (has_key) "set" else "missing", "\n")
  print(model_file_status(pilot_models()), row.names = FALSE)
  if (!has_key) quit(status = 1L)
} else {
  if (options$mode %in% c("execute-deepseek", "execute-all")) {
    result <- execute_deepseek_pilot(api_matrix, api_checkpoint,
                                     limit = options$limit, resume = options$resume)
    cat("deepseek planned:", result$n_planned, " completed:", result$n_completed,
        " errors:", result$n_errors, "\n")
    if (result$n_completed > 0L) {
      results <- checkpoint_to_pilot_results(api_checkpoint, api_matrix)
      write_pilot_results(results, "data/derived/formal_deepseek/results.csv")
    }
    if (result$n_errors > 0L) quit(status = 1L)
  }
  if (options$mode %in% c("execute-local", "execute-all")) {
    result <- execute_pilot_llamacpp(local_matrix, pilot_models(), local_checkpoint,
                                     limit = options$limit, resume = options$resume)
    cat("local planned:", result$n_planned, " completed:", result$n_completed,
        " errors:", result$n_errors, "\n")
    if (result$n_completed > 0L) {
      results <- checkpoint_to_pilot_results(local_checkpoint, local_matrix)
      write_pilot_results(results, "data/derived/formal/results.csv")
    }
    if (result$n_errors > 0L) quit(status = 1L)
  }
}
