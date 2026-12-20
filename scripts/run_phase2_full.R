#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

gate <- read.csv("data/derived/revision/phase2_gate.csv", stringsAsFactors = FALSE)
if (!all(gate$gate_pass)) stop("Cost gate did not pass; full execution is not authorized.", call. = FALSE)
matrix <- revision_strict_matrix(revision_strict_new_models(), "full")
stopifnot(nrow(matrix) == 18000L)
for (model in revision_strict_new_models()) {
  cat("Full strict-output:", model, "\n", file = stderr())
  result <- revision_execute_matrix(matrix, model, resume = TRUE, progress_every = 50L)
  if (result$n_errors > 0L || isTRUE(result$aborted)) stop("Full execution failed for ", model, call. = FALSE)
  checkpoint <- file.path(prompt_ablation_model_dir("strict-output", model), "checkpoint.jsonl")
  details <- hosted_smoke_details(checkpoint)
  details <- details[details$request_id %in% matrix$request_id[matrix$model_id == model], , drop = FALSE]
  audit <- prompt_ablation_audit(matrix[matrix$model_id == model, ], details)
  if (audit$missing > 0L || isTRUE(audit$routing_mismatches > 0L) ||
      isTRUE(audit$generation_mismatches > 0L)) {
    stop("Full audit failed for ", model, call. = FALSE)
  }
  results <- checkpoint_to_pilot_results(checkpoint, matrix[matrix$model_id == model, ])
  write_pilot_results(results, file.path(prompt_ablation_model_dir("strict-output", model), "results.csv"))
}
cat("All five new strict-output models completed.\n", file = stderr())
