#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

matrix <- revision_strict_matrix(revision_strict_new_models(), "calibration")
stopifnot(nrow(matrix) == 1800L, length(unique(matrix$state_id)) == 60L)
chunks <- list()
for (model in revision_strict_new_models()) {
  cat("Calibrating", model, "\n", file = stderr())
  result <- revision_execute_matrix(matrix, model, resume = TRUE, progress_every = 50L)
  if (result$n_errors > 0L || isTRUE(result$aborted)) stop("Calibration failed for ", model, call. = FALSE)
  checkpoint <- file.path(prompt_ablation_model_dir("strict-output", model), "checkpoint.jsonl")
  details <- hosted_smoke_details(checkpoint)
  details <- details[details$request_id %in% matrix$request_id[matrix$model_id == model], , drop = FALSE]
  checked <- revision_calibration_audit(matrix[matrix$model_id == model, ], details)
  if (checked$audit$missing > 0L || isTRUE(checked$audit$routing_mismatches > 0L) ||
      isTRUE(checked$audit$generation_mismatches > 0L) || checked$audit$truncated > 0L) {
    stop("Calibration audit failed for ", model, call. = FALSE)
  }
  write_csv_return(details, file.path(prompt_ablation_model_dir("strict-output", model), "calibration_details.csv"))
  chunks[[model]] <- revision_phase2_usage(details)
}
usage <- bind_main_details(chunks)
revision_write(usage, "phase2_calibration_usage.csv")
audit <- do.call(rbind, lapply(revision_strict_new_models(), function(model) {
  checkpoint <- file.path(prompt_ablation_model_dir("strict-output", model), "checkpoint.jsonl")
  details <- hosted_smoke_details(checkpoint)
  prompt_ablation_audit(matrix[matrix$model_id == model, ], details)
}))
revision_write(audit, "phase2_calibration_audit.csv")
gate <- revision_phase2_cost_gate(usage)
total <- unique(gate$projected_total_cost_usd)
deepseek_peak <- sum(gate$peak_usd, na.rm = TRUE)
revision_write(gate, "phase2_gate.csv")
print(gate, row.names = FALSE)
cat("Total projected cost:", total, "USD; DeepSeek peak:", deepseek_peak, "\n")
if (!all(gate$gate_pass)) stop("Cost gate failed: projected full cost exceeds $8.", call. = FALSE)
cat("Cost gate passed; GPT-6 Sol eligible for sensitivity if its projected cost is <= $2:",
    gate$projected_cost_usd[gate$model_id == "gpt-6-sol"] <= 2, "\n")
