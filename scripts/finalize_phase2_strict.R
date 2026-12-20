#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

strict <- read.csv("data/derived/ablation/strict-output/results.csv", stringsAsFactors = FALSE)
stopifnot(nrow(strict) == 36000L, length(unique(strict$model_id)) == 10L)
main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
main$condition <- "blind-native"
hint <- read.csv("data/derived/ablation/invariance-hint/results.csv", stringsAsFactors = FALSE)
hint$condition <- "invariance-hint"
strict$condition <- "strict-output"
all_results <- bind_main_details(list(main, hint, strict))
revision_write(revision_ablation_aligned(all_results, "strict-output", n_boot = 10000L),
               "strict_contrasts_aligned.csv")
revision_write(do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  revision_intervention_quadrants(all_results, condition, n_boot = 10000L)
})), "intervention_valid_quadrants.csv")
revision_write(do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  revision_calibration_complement(all_results, condition, n_boot = 10000L)
})), "calibration_vs_complement.csv")

details <- revision_checkpoint_details()
revision_write(revision_system_config(details), "system_config_summary.csv")
revision_write(revision_drift_audit(details, all_results), "serving_drift_audit.csv")
revision_write(revision_prompt_mechanisms(details), "prompt_mechanism_tokens_errors.csv")
loaded <- load_prompt_ablation_results("strict-output", require_complete = TRUE)
usage <- revision_phase2_usage(loaded$details)
write_csv_return(usage, "data/derived/ablation/strict-output/full_usage_by_model.csv")
stopifnot(all(loaded$audit$completed == 3600L), all(usage$n_calls == 3600L))
revision_write(loaded$audit, "strict_final_audit.csv")

output_files <- list.files("data/derived/revision", pattern = "[.]csv$", full.names = FALSE,
                           recursive = TRUE)
output_files <- setdiff(output_files, "manifest.csv")
manifest <- data.frame(
  file = output_files,
  rows = vapply(output_files, function(path) nrow(read.csv(file.path("data/derived/revision", path))), integer(1)),
  sha256 = vapply(output_files, function(path) digest::digest(file.path("data/derived/revision", path), algo = "sha256", file = TRUE), character(1)),
  stringsAsFactors = FALSE
)
revision_write(manifest, "manifest.csv")
cat("Strict-output ten-model analysis finalized.\n", file = stderr())
