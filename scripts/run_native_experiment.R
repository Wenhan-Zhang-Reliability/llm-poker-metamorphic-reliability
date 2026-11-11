#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

parse_native_args <- function(args) {
  options <- list(mode = "dry-run", resume = FALSE, limit = NULL)
  i <- 1L
  while (i <= length(args)) {
    argument <- args[i]
    if (argument %in% c("-h", "--help")) {
      cat("Usage: Rscript scripts/run_native_experiment.R [--dry-run|--smoke|--execute-local|--execute-deepseek|--execute-all] [--resume] [--limit N]\n")
      quit(save = "no", status = 0L)
    } else if (argument == "--dry-run") {
      options$mode <- "dry-run"
    } else if (argument == "--smoke") {
      options$mode <- "smoke"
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
  options
}

options <- parse_native_args(commandArgs(trailingOnly = TRUE))
sampled <- readRDS("data/experiment/formal_sampled_states.rds")
models <- rbind(pilot_models(), deepseek_model()[names(pilot_models())])
native_matrix <- build_native_matrix(sampled$states, models, repeats = 2)
dir.create("data/experiment", recursive = TRUE, showWarnings = FALSE)
write_pilot_matrix(native_matrix, "data/experiment/native_matrix.csv")
local_matrix <- native_matrix[native_matrix$model_id != "deepseek-flash", , drop = FALSE]
api_matrix <- native_matrix[native_matrix$model_id == "deepseek-flash", , drop = FALSE]
local_checkpoint <- "data/derived/formal_native/checkpoint.jsonl"
api_checkpoint <- "data/derived/formal_native_deepseek/checkpoint.jsonl"

if (options$mode == "dry-run") {
  has_key <- nzchar(Sys.getenv("DEEPSEEK_API_KEY")) ||
    nzchar(deepseek_windows_env("User")) || nzchar(deepseek_windows_env("Machine"))
  cat("mode: dry-run\n")
  cat("states:", length(unique(native_matrix$state_id)), "\n")
  cat("requests:", nrow(native_matrix), "\n")
  cat("local requests:", nrow(local_matrix), "\n")
  cat("deepseek requests:", nrow(api_matrix), "\n")
  cat("DEEPSEEK_API_KEY:", if (has_key) "set" else "missing", "\n")
  print(model_file_status(pilot_models()), row.names = FALSE)
  if (!has_key) quit(status = 1L)
} else {
  local_limit <- if (options$mode == "smoke" && is.null(options$limit)) 30L else options$limit
  api_limit <- if (options$mode == "smoke" && is.null(options$limit)) 6L else options$limit
  if (options$mode %in% c("smoke", "execute-local", "execute-all")) {
    result <- execute_pilot_llamacpp(local_matrix, pilot_models(), local_checkpoint,
                                     limit = local_limit, resume = options$resume)
    cat("local planned:", result$n_planned, " completed:", result$n_completed,
        " errors:", result$n_errors, "\n")
    if (result$n_errors > 0L) quit(status = 1L)
  }
  if (options$mode %in% c("smoke", "execute-deepseek", "execute-all")) {
    result <- execute_deepseek_pilot(api_matrix, api_checkpoint,
                                     limit = api_limit, resume = options$resume)
    cat("deepseek planned:", result$n_planned, " completed:", result$n_completed,
        " errors:", result$n_errors, "\n")
    if (result$n_errors > 0L) quit(status = 1L)
  }
}
