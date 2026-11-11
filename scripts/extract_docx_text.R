args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Usage: Rscript scripts/extract_docx_text.R <file.docx>")
path <- args[1L]
x <- paste(readLines(unz(path, "word/document.xml"), warn = FALSE), collapse = "")
paragraphs <- regmatches(x, gregexpr("<w:p[ >].*?</w:p>", x, perl = TRUE))[[1L]]
decode <- function(s) {
  s <- gsub("&lt;", "<", s, fixed = TRUE)
  s <- gsub("&gt;", ">", s, fixed = TRUE)
  s <- gsub("&quot;", "\"", s, fixed = TRUE)
  s <- gsub("&apos;", "'", s, fixed = TRUE)
  gsub("&amp;", "&", s, fixed = TRUE)
}
out <- vapply(paragraphs, function(p) {
  texts <- regmatches(p, gregexpr("<w:t[^>]*>.*?</w:t>", p, perl = TRUE))[[1L]]
  texts <- sub("^<w:t[^>]*>", "", texts)
  texts <- sub("</w:t>$", "", texts)
  decode(paste(texts, collapse = ""))
}, character(1))
out <- out[nzchar(out)]
cat(seq_along(out), out, sep = "\t", fill = TRUE)
