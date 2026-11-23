text <- paste(readLines("paper/entcom/main.tex", warn = FALSE), collapse = "\n")
cite_groups <- regmatches(text, gregexpr("\\\\cite\\{[^}]+\\}", text))[[1L]]
cite_keys <- unique(unlist(lapply(cite_groups, function(x) {
  strsplit(gsub("^\\\\cite\\{|\\}$", "", x), ",", fixed = TRUE)[[1L]]
})))
bib_groups <- regmatches(text, gregexpr("\\\\bibitem\\{[^}]+\\}", text))[[1L]]
bib_keys <- gsub("^\\\\bibitem\\{|\\}$", "", bib_groups)
ref_groups <- regmatches(text, gregexpr("\\\\ref\\{[^}]+\\}", text))[[1L]]
ref_keys <- unique(gsub("^\\\\ref\\{|\\}$", "", ref_groups))
label_groups <- regmatches(text, gregexpr("\\\\label\\{[^}]+\\}", text))[[1L]]
label_keys <- unique(gsub("^\\\\label\\{|\\}$", "", label_groups))
missing_citations <- setdiff(cite_keys, bib_keys)
missing_labels <- setdiff(ref_keys, label_keys)
cat("Citation keys:", length(cite_keys), "; bibliography entries:", length(bib_keys), "\n")
cat("Missing citations:", paste(missing_citations, collapse = ", "), "\n")
cat("Unresolved labels:", paste(missing_labels, collapse = ", "), "\n")
stopifnot(length(missing_citations) == 0L, length(bib_keys) == 26L, length(missing_labels) == 0L)
