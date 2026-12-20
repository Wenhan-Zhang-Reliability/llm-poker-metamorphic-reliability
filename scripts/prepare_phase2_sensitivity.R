#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

sampled <- revision_sensitivity_design(seed = 20261220L)
stopifnot(length(sampled$states) == 120L, nrow(sampled$design) == 16L)
write_csv_return(sampled$design, "data/experiment/sensitivity_sampling_design.csv")
saveRDS(sampled$states, "data/experiment/sensitivity_states.rds")
audit <- revision_sensitivity_transform_audit(sampled$states)
dir.create("data/derived/revision/sensitivity", recursive = TRUE, showWarnings = FALSE)
write_csv_return(audit, "data/derived/revision/sensitivity/transform_audit.csv")
if (!all(audit$oracle_pass) || !all(audit$round_trip_pass)) {
  failures <- audit[!audit$oracle_pass | !audit$round_trip_pass, ]
  print(failures, row.names = FALSE)
  stop("Sensitivity transform audit failed.", call. = FALSE)
}

gate <- read.csv("data/derived/revision/phase2_gate.csv", stringsAsFactors = FALSE)
use_sol <- gate$projected_cost_usd[gate$model_id == "gpt-6-sol"] <= 2
fifth <- if (use_sol) "gpt-6-sol" else "k3.1-pro"
models <- c("qwen25-3b", "gemma2-2b", "deepseek-flash", "deepseek-v4-pro", fifth)
matrix <- revision_sensitivity_matrix(sampled$states, models)
stopifnot(nrow(matrix) == 7200L, length(unique(matrix$request_id)) == 7200L)
write_pilot_matrix(matrix, "data/experiment/sensitivity_matrix.csv")
cat("Sensitivity sampling and transform audit passed. Fifth model:", fifth, "\n")
print(sampled$design, row.names = FALSE)
