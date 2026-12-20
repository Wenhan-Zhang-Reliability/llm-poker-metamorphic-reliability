#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)
args <- commandArgs(trailingOnly = TRUE)
n_boot <- if (length(args) == 2L && args[1L] == "--n-boot") as.integer(args[2L]) else 10000L
stopifnot(!is.na(n_boot), n_boot > 0L)

main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
main$condition <- "blind-native"
ablation <- do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  x <- read.csv(file.path("data/derived/ablation", condition, "results.csv"), stringsAsFactors = FALSE)
  x$condition <- condition
  x
}))
all_results <- bind_main_details(list(main, ablation))
details <- revision_checkpoint_details()

revision_write(revision_drift_audit(details, all_results), "serving_drift_audit.csv")
revision_write(revision_family_contrasts(main, n_boot = n_boot), "family_contrasts_aligned.csv")
revision_write(revision_ablation_aligned(all_results, "invariance-hint", n_boot = n_boot),
               "hint_contrasts_aligned.csv")
revision_write(revision_ablation_aligned(all_results, "strict-output", n_boot = n_boot),
               "strict_contrasts_aligned.csv")
canonical <- read.csv("data/derived/formal/combined_results.csv", stringsAsFactors = FALSE)
native <- read.csv("data/derived/formal_native/combined_native_results.csv", stringsAsFactors = FALSE)
revision_write(revision_interface_contrasts(canonical, native, n_boot = n_boot),
               "interface_serialization_contrasts.csv")

output_files <- list.files("data/derived/revision", pattern = "[.]csv$", full.names = FALSE)
output_files <- setdiff(output_files, "manifest.csv")
manifest <- data.frame(
  file = output_files,
  rows = vapply(output_files, function(path) nrow(read.csv(file.path("data/derived/revision", path))), integer(1)),
  sha256 = vapply(output_files, function(path) digest::digest(file.path("data/derived/revision", path), algo = "sha256", file = TRUE), character(1)),
  stringsAsFactors = FALSE
)
revision_write(manifest, "manifest.csv")
cat("Revision hotfix complete.\n", file = stderr())
