#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

parse_ablation_args <- function(args) {
  options <- list(condition = NULL, models = NULL, mode = "full", execute = FALSE,
                  resume = FALSE, worker = FALSE)
  i <- 1L
  while (i <= length(args)) {
    arg <- args[i]
    if (arg == "--condition") {
      i <- i + 1L
      if (i > length(args)) stop("--condition needs a value.", call. = FALSE)
      options$condition <- args[i]
    } else if (arg == "--models") {
      i <- i + 1L
      if (i > length(args)) stop("--models needs a comma-separated value.", call. = FALSE)
      options$models <- strsplit(args[i], ",", fixed = TRUE)[[1L]]
    } else if (arg == "--smoke") {
      options$mode <- "smoke"
    } else if (arg == "--calibration") {
      options$mode <- "calibration"
    } else if (arg == "--execute") {
      options$execute <- TRUE
    } else if (arg == "--resume") {
      options$resume <- TRUE
    } else if (arg == "--worker") {
      options$worker <- TRUE
    } else if (arg == "--dry-run") {
      options$execute <- FALSE
    } else {
      stop("Unknown argument: ", arg, call. = FALSE)
    }
    i <- i + 1L
  }
  if (is.null(options$condition)) stop("--condition is required.", call. = FALSE)
  options$condition <- match.arg(options$condition, prompt_ablation_conditions())
  if (is.null(options$models)) options$models <- prompt_ablation_models(options$condition)
  options
}

options <- parse_ablation_args(commandArgs(trailingOnly = TRUE))
full_matrix <- build_prompt_ablation_matrix(options$models, options$condition)
matrix <- prompt_ablation_mode_matrix(full_matrix, options$mode)
is_full_panel <- setequal(options$models, prompt_ablation_models(options$condition)) &&
  length(options$models) == length(prompt_ablation_models(options$condition))
if (!options$worker && is_full_panel) {
  matrix_path <- file.path("data/experiment", "ablation", paste0(options$condition, "_matrix.csv"))
  write_pilot_matrix(full_matrix, matrix_path)
}

cat("condition:", options$condition, "\n")
cat("mode:", options$mode, "\n")
cat("models:", length(unique(matrix$model_id)), "\n")
cat("states:", length(unique(matrix$state_id)), "\n")
cat("requests:", nrow(matrix), "\n")
print(aggregate(request_id ~ model_id, matrix, length), row.names = FALSE)
local_models <- intersect(options$models, c("qwen25-3b", "gemma2-2b"))
if (length(local_models)) {
  print(model_file_status(pilot_models()[pilot_models()$model_id %in% local_models, ]), row.names = FALSE)
}

if (options$execute) {
  for (model_id in options$models) {
    model_rows <- matrix[matrix$model_id == model_id, , drop = FALSE]
    model_dir <- prompt_ablation_model_dir(options$condition, model_id, options$mode == "smoke")
    checkpoint <- file.path(model_dir, "checkpoint.jsonl")
    result <- if (model_id %in% c("qwen25-3b", "gemma2-2b")) {
      execute_pilot_llamacpp(model_rows, pilot_models(), checkpoint, resume = options$resume,
                             progress_every = 25L)
    } else if (model_id %in% c("deepseek-flash", "deepseek-v4-pro")) {
      execute_deepseek_pilot(model_rows, checkpoint, resume = options$resume,
                             model_id = model_id, max_tokens = 32L, thinking_type = "disabled")
    } else {
      execute_hosted_api(model_rows, checkpoint, resume = options$resume,
                         progress_every = 25L,
                         timeout_seconds = if (model_id == "k3.1-pro") 600 else 180)
    }
    cat(model_id, "planned:", result$n_planned, "completed:", result$n_completed,
        "errors:", result$n_errors, "aborted:", isTRUE(result$aborted), "\n")
    if (file.exists(checkpoint)) {
      details <- hosted_smoke_details(checkpoint)
      details <- details[details$request_id %in% model_rows$request_id, , drop = FALSE]
      write_csv_return(details, file.path(model_dir, "details.csv"))
      audit <- prompt_ablation_audit(model_rows, details)
      write_csv_return(audit, file.path(model_dir, "audit.csv"))
      cat(model_id, "audit completed:", audit$completed, "missing:", audit$missing,
          "parse failures:", audit$parse_failures, "\n")
      if (audit$missing > 0L || isTRUE(audit$routing_mismatches > 0L) ||
          isTRUE(audit$generation_mismatches > 0L)) {
        stop("Ablation audit failed for ", model_id, call. = FALSE)
      }
    }
    if (result$n_errors > 0L || isTRUE(result$aborted)) {
      stop("Execution stopped after API/transport errors for ", model_id, call. = FALSE)
    }
  }
}

if (!options$worker) {
  model_dirs <- prompt_ablation_model_dir(options$condition, options$models, options$mode == "smoke")
  detail_chunks <- lapply(model_dirs, function(model_dir) {
    checkpoint <- file.path(model_dir, "checkpoint.jsonl")
    if (file.exists(checkpoint)) return(hosted_smoke_details(checkpoint))
    detail_path <- file.path(model_dir, "details.csv")
    if (file.exists(detail_path)) return(read.csv(detail_path, stringsAsFactors = FALSE))
    data.frame()
  })
  detail_chunks <- Filter(function(x) nrow(x) > 0L, detail_chunks)
  if (length(detail_chunks)) {
    details <- bind_main_details(detail_chunks)
    details <- details[details$request_id %in% matrix$request_id, , drop = FALSE]
    output_dir <- if (options$mode == "smoke") {
      file.path("data/derived/ablation_smoke", options$condition)
    } else {
      file.path("data/derived/ablation", options$condition)
    }
    audit <- prompt_ablation_audit(matrix, details)
    write_csv_return(audit, file.path(output_dir, paste0(options$mode, "_audit.csv")))
    usage <- main_usage_with_deepseek_cost(details)
    write_csv_return(usage, file.path(output_dir, paste0(options$mode, "_usage_by_model.csv")))
    print(audit, row.names = FALSE)
    print(usage[c("model_id", "n_calls", "n_parsed", "n_truncated", "n_empty",
                  "prompt_tokens", "completion_tokens", "reported_cost", "off_peak_usd", "peak_usd")],
          row.names = FALSE)
  }
}
