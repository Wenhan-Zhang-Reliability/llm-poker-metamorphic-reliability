#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

tog_build_figures()
tog_build_tables()
outputs <- c(list.files("paper/tog/figures", full.names = TRUE),
             list.files("paper/tog/tables", full.names = TRUE))
manifest <- data.frame(
  path = outputs,
  bytes = file.info(outputs)$size,
  sha256 = vapply(outputs, digest::digest, character(1), algo = "sha256", file = TRUE),
  generated_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
  stringsAsFactors = FALSE
)
write_csv_return(manifest, "paper/tog/assets_manifest.csv")
cat("Generated", length(outputs), "paper assets.\n")
print(manifest[c("path", "bytes")], row.names = FALSE)
