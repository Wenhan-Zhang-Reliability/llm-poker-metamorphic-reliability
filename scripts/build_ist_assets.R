#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

ist_build_cross_occasion(n_boot = 10000L)
variance <- read.csv("data/derived/main_native/variance_components.csv", stringsAsFactors = FALSE)
revision_write(variance, "variance_components.csv")
ist_build_corpus_summary()
outputs <- ist_build_figures()
ist_update_manifest()
cat("IST assets complete:", length(outputs), "figure files.\n")
