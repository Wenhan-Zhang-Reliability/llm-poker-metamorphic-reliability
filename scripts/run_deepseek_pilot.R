#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) {
  root <- dirname(root)
}
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files(file.path(root, "R"), pattern = "[.]R$", full.names = TRUE)) source(file)

parse_deepseek_args <- function(args) {
  options <- list(mode = "dry-run", resume = FALSE, limit = NULL)
  i <- 1L
  while (i <= length(args)) {
    argument <- args[i]
    if (argument %in% c("-h", "--help")) {
      cat("Usage: Rscript scripts/run_deepseek_pilot.R [--dry-run|--smoke|--execute] [--resume] [--limit N]\n")
      quit(save = "no", status = 0L)
    } else if (argument == "--dry-run") {
      options$mode <- "dry-run"
    } else if (argument == "--smoke") {
      options$mode <- "smoke"
      options$limit <- 16L
    } else if (argument == "--execute") {
      options$mode <- "execute"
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

options <- parse_deepseek_args(commandArgs(trailingOnly = TRUE))
pilot_matrix <- utils::read.csv("data/experiment/pilot_matrix.csv", stringsAsFactors = FALSE)
deepseek_matrix <- deepseek_pilot_matrix(pilot_matrix)
dir.create("data/derived/deepseek_pilot", recursive = TRUE, showWarnings = FALSE)
write_csv_return(deepseek_matrix, "data/experiment/deepseek_pilot_matrix.csv")
checkpoint_path <- "data/derived/deepseek_pilot/checkpoint.jsonl"

if (options$mode == "dry-run") {
  has_key <- nzchar(Sys.getenv("DEEPSEEK_API_KEY")) ||
    nzchar(deepseek_windows_env("User")) ||
    nzchar(deepseek_windows_env("Machine"))
  completed <- completed_request_ids(checkpoint_path)
  pending <- setdiff(deepseek_matrix$request_id, completed)
  cat("mode: dry-run\n")
  cat("requests:", nrow(deepseek_matrix), "\n")
  cat("completed:", length(intersect(deepseek_matrix$request_id, completed)), "\n")
  cat("pending:", length(pending), "\n")
  cat("DEEPSEEK_API_KEY:", if (has_key) "set" else "missing", "\n")
  if (!has_key) quit(status = 1L)
} else {
  result <- execute_deepseek_pilot(
    deepseek_matrix,
    checkpoint_path = checkpoint_path,
    limit = options$limit,
    resume = options$resume || options$mode == "execute"
  )
  cat("mode:", options$mode, "\n")
  cat("planned:", result$n_planned, "\n")
  cat("completed:", result$n_completed, "\n")
  cat("errors:", result$n_errors, "\n")
  if (result$n_completed > 0L) {
    results <- checkpoint_to_pilot_results(checkpoint_path, deepseek_matrix)
    results_path <- write_pilot_results(results, "data/derived/deepseek_pilot/results.csv")
    summary_path <- write_csv_return(
      summarize_pilot_results(results),
      "data/derived/deepseek_pilot/summary_by_representation.csv"
    )
    cat("results:", results_path, "\n")
    cat("summary:", summary_path, "\n")
  }
  if (result$n_errors > 0L) quit(status = 1L)
}
