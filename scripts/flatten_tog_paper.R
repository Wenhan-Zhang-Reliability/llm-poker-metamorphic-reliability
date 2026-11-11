#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)

main_path <- "paper/tog/main.tex"
template_path <- "paper/tog/main.template"
lines <- readLines(if (file.exists(template_path)) template_path else main_path, warn = FALSE)
input_pattern <- "^\\s*\\\\input\\{([^}]+)\\}\\s*$"
flatten_level <- function(lines) {
  out <- list()
  for (line in lines) {
    if (grepl(input_pattern, line)) {
      target <- sub(input_pattern, "\\1", line)
      if (!grepl("[.]tex$", target)) target <- paste0(target, ".tex")
      path <- file.path("paper/tog", target)
      if (!file.exists(path)) stop("Cannot flatten missing input: ", path, call. = FALSE)
      out[[length(out) + 1L]] <- readLines(path, warn = FALSE)
    } else {
      out[[length(out) + 1L]] <- line
    }
  }
  unlist(out, use.names = FALSE)
}
while (any(grepl(input_pattern, lines))) lines <- flatten_level(lines)
lines <- lines[!grepl("^\\s*\\\\cite\\{IEEEexample:BSTcontrol\\}\\s*$", lines)]

bibliography_rows <- grep("^\\s*\\\\bibliography(style)?\\{", lines)
if (length(bibliography_rows)) {
  start <- min(bibliography_rows)
  end <- max(bibliography_rows)
  bbl <- readLines("paper/tog/main.bbl", warn = FALSE)
  lines <- c(lines[seq_len(start - 1L)], bbl, lines[(end + 1L):length(lines)])
}

if (any(grepl("^\\s*\\\\input\\{", lines)) || any(grepl("^\\s*\\\\bibliography", lines))) {
  stop("Flattened manuscript still contains external TeX/BibTeX inputs.", call. = FALSE)
}
if (!any(grepl("^\\s*\\\\begin\\{thebibliography\\}", lines))) {
  stop("Flattened manuscript has no embedded bibliography.", call. = FALSE)
}
writeLines(lines, main_path, useBytes = TRUE)
cat("Flattened", main_path, "to", length(lines), "lines.\n")
