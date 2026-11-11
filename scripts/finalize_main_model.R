#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Usage: Rscript scripts/finalize_main_model.R <model-id>", call. = FALSE)
model_id <- args[1L]
if (!model_id %in% main_model_ids()) stop("Unknown main model id.", call. = FALSE)

loaded <- load_main_results(model_id)
model_dir <- file.path("data/derived/main_native", model_id)
spec <- main_model_specs()
checkpoint <- spec$checkpoint[spec$model_id == model_id]
details <- hosted_smoke_details(checkpoint)
details <- details[details$model_id == model_id, , drop = FALSE]
write_csv_return(details, file.path(model_dir, "details.csv"))
write_pilot_results(loaded$results, file.path(model_dir, "results.csv"))
write_csv_return(loaded$audit, file.path(model_dir, "final_audit.csv"))
summary <- main_metric_summary(loaded$results, "model_id")
write_csv_return(summary, file.path(model_dir, "final_summary.csv"))
print(loaded$audit, row.names = FALSE)
print(summary, row.names = FALSE)
