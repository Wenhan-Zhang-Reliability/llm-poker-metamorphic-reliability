#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

matrix <- read.csv("data/experiment/sensitivity_matrix.csv", stringsAsFactors = FALSE)
audit <- read.csv("data/derived/revision/sensitivity/transform_audit.csv", stringsAsFactors = FALSE)
if (!all(audit$oracle_pass) || !all(audit$round_trip_pass)) stop("Transform audit has not passed.", call. = FALSE)
models <- unique(matrix$model_id)
result_chunks <- list()
audit_chunks <- list()
for (model in models) {
  cat("Sensitivity execution:", model, "\n", file = stderr())
  dir <- file.path("data/derived/revision/sensitivity", model)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  checkpoint <- file.path(dir, "checkpoint.jsonl")
  rows <- matrix[matrix$model_id == model, , drop = FALSE]
  if (model %in% c("qwen25-3b", "gemma2-2b")) {
    result <- execute_pilot_llamacpp(rows, pilot_models(), checkpoint, resume = TRUE, progress_every = 50L)
  } else if (model %in% c("deepseek-flash", "deepseek-v4-pro")) {
    result <- execute_deepseek_pilot(rows, checkpoint, resume = TRUE, model_id = model,
                                     max_tokens = 32L, thinking_type = "disabled", progress_every = 50L)
  } else {
    result <- execute_hosted_api(rows, checkpoint, resume = TRUE, progress_every = 50L,
                                 timeout_seconds = if (model == "k3.1-pro") 600 else 180)
  }
  if (result$n_errors > 0L || isTRUE(result$aborted)) stop("Sensitivity execution failed for ", model, call. = FALSE)
  details <- hosted_smoke_details(checkpoint)
  details <- details[details$request_id %in% rows$request_id, , drop = FALSE]
  audit_model <- prompt_ablation_audit(rows, details)
  if (audit_model$missing > 0L || isTRUE(audit_model$routing_mismatches > 0L) ||
      isTRUE(audit_model$generation_mismatches > 0L)) {
    stop("Sensitivity audit failed for ", model, call. = FALSE)
  }
  audit_chunks[[model]] <- audit_model
  results <- checkpoint_to_pilot_results(checkpoint, rows)
  result_chunks[[model]] <- results
  write_pilot_results(results, file.path(dir, "results.csv"))
}
results <- do.call(rbind, result_chunks)
stopifnot(nrow(results) == 7200L, length(unique(results$request_id)) == 7200L)
write_pilot_results(results, "data/derived/revision/sensitivity/results.csv")
audit <- do.call(rbind, audit_chunks)
write_csv_return(audit, "data/derived/revision/sensitivity/audit.csv")
details <- bind_main_details(lapply(models, function(model) {
  hosted_smoke_details(file.path("data/derived/revision/sensitivity", model, "checkpoint.jsonl"))
}))
usage <- revision_phase2_usage(details, target_calls = 1440L)
write_csv_return(usage, "data/derived/revision/sensitivity/usage_by_model.csv")
revision_write(revision_sensitivity_summary(results, n_boot = 10000L), "sensitivity/summary_by_model_representation.csv")
revision_write(revision_sensitivity_contrasts(results, n_boot = 10000L), "sensitivity/transformation_contrasts.csv")
cat("Sensitivity experiment and analysis complete.\n", file = stderr())
