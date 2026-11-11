#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) {
  root <- dirname(root)
}
if (!file.exists(file.path(root, "DESCRIPTION"))) {
  stop("Cannot locate project root containing DESCRIPTION.", call. = FALSE)
}
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files(file.path(root, "R"), pattern = "[.]R$", full.names = TRUE)) source(file)

parse_pilot_args <- function(args) {
  options <- list(dry_run = TRUE, execute = FALSE, resume = FALSE, limit = NULL)
  explicit_dry_run <- FALSE
  i <- 1L
  while (i <= length(args)) {
    argument <- args[i]
    if (argument %in% c("-h", "--help")) {
      cat("Usage: Rscript scripts/run_pilot.R [--dry-run|--execute] [--resume] [--limit N]\n")
      quit(save = "no", status = 0L)
    } else if (argument == "--dry-run") {
      options$dry_run <- TRUE
      explicit_dry_run <- TRUE
    } else if (argument == "--execute") {
      options$execute <- TRUE
      options$dry_run <- FALSE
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
  if (options$execute && explicit_dry_run) {
    stop("--execute and --dry-run cannot be combined.", call. = FALSE)
  }
  if (!is.null(options$limit) && (is.na(options$limit) || options$limit < 1L)) {
    stop("--limit must be a positive integer.", call. = FALSE)
  }
  options
}

options <- parse_pilot_args(commandArgs(trailingOnly = TRUE))
preflop <- read_pokerbench_csv("data/raw/pokerbench/preflop_1k_test_set_game_scenario_information.csv",
                               "preflop")
postflop <- read_pokerbench_csv("data/raw/pokerbench/postflop_10k_test_set_game_scenario_information.csv",
                                "postflop")
sampled <- pilot_sample_states(preflop, postflop)
pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models(), repeats = 2)
dir.create("data/experiment", recursive = TRUE, showWarnings = FALSE)
saveRDS(sampled, "data/experiment/pilot_sampled_states.rds")
write_csv_return(sampled$design, "data/experiment/pilot_sampling_design.csv")
write_pilot_matrix(pilot_matrix, "data/experiment/pilot_matrix.csv")
checkpoint_path <- "data/derived/pilot/checkpoint.jsonl"
if (isTRUE(options$dry_run)) {
  result <- execute_pilot(
    pilot_matrix,
    models = pilot_models(),
    checkpoint_path = checkpoint_path,
    dry_run = TRUE,
    limit = options$limit,
    resume = options$resume
  )
  cat("mode: dry-run\n")
  cat("sampled states:", length(sampled$states), "\n")
  cat("requests:", result$n_requests, "\n")
  cat("completed:", result$n_completed, "\n")
  cat("pending:", result$n_pending, "\n")
  cat("planned:", result$n_planned, "\n")
  cat("missing models:", if (length(result$missing_models)) paste(result$missing_models, collapse = ", ") else "none", "\n")
  print(result$models, row.names = FALSE)
} else {
  result <- execute_pilot_llamacpp(
    pilot_matrix,
    models = pilot_models(),
    checkpoint_path = checkpoint_path,
    limit = options$limit,
    resume = options$resume
  )
  cat("mode: execute\n")
  cat("planned:", result$n_planned, "\n")
  cat("completed:", result$n_completed, "\n")
  cat("errors:", result$n_errors, "\n")
  if (result$n_completed > 0L) {
    results <- checkpoint_to_pilot_results(checkpoint_path, pilot_matrix)
    results_path <- write_pilot_results(results, "data/derived/pilot/results.csv")
    summary_path <- write_csv_return(
      summarize_pilot_results(results),
      "data/derived/pilot/summary_by_model_representation.csv"
    )
    cat("results:", results_path, "\n")
    cat("summary:", summary_path, "\n")
  }
}
