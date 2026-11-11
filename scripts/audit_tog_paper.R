#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

main <- readLines("paper/tog/main.tex", warn = FALSE)
input_sections <- sub(".*\\\\input\\{(sections/[^}]+)\\}.*", "\\1", grep("\\\\input\\{sections/", main, value = TRUE))
section_paths <- if (length(input_sections)) paste0(file.path("paper/tog", input_sections), ".tex") else character()
if (length(section_paths) && any(!file.exists(section_paths))) stop("Missing manuscript sections.")
sections <- if (length(section_paths)) {
  vapply(section_paths, function(path) paste(readLines(path, warn = FALSE), collapse = "\n"), character(1))
} else {
  character()
}
text <- paste(c(main, sections), collapse = "\n")
bib <- paste(readLines("paper/tog/references.bib", warn = FALSE), collapse = "\n")

cite_groups <- regmatches(text, gregexpr("\\\\cite\\{[^}]+\\}", text))[[1L]]
cite_keys <- unique(unlist(lapply(cite_groups, function(x) {
  strsplit(gsub("^\\\\cite\\{|\\}$", "", x), ",", fixed = TRUE)[[1L]]
})))
bib_keys <- regmatches(bib, gregexpr("@[A-Za-z]+\\{[^,]+", bib))[[1L]]
bib_keys <- sub("^@[A-Za-z]+\\{", "", bib_keys)
missing_citations <- setdiff(cite_keys, bib_keys)

ref_keys <- regmatches(text, gregexpr("\\\\ref\\{[^}]+\\}", text))[[1L]]
ref_keys <- unique(gsub("^\\\\ref\\{|\\}$", "", ref_keys))
label_keys <- regmatches(text, gregexpr("\\\\label\\{[^}]+\\}", text))[[1L]]
label_keys <- unique(gsub("^\\\\label\\{|\\}$", "", label_keys))
table_files <- list.files("paper/tog/tables", pattern = "[.]tex$", full.names = TRUE)
table_text <- paste(vapply(table_files, function(path) {
  paste(readLines(path, warn = FALSE), collapse = "\n")
}, character(1)), collapse = "\n")
table_labels <- regmatches(table_text, gregexpr("\\\\label\\{[^}]+\\}", table_text))[[1L]]
table_labels <- unique(gsub("^\\\\label\\{|\\}$", "", table_labels))
label_keys <- unique(c(label_keys, table_labels))
missing_refs <- setdiff(ref_keys, label_keys)

main_results <- read.csv("data/derived/main_native/summary_by_model.csv", stringsAsFactors = FALSE)
hint_audit <- read.csv("data/derived/ablation/invariance-hint/audit.csv", stringsAsFactors = FALSE)
strict_audit <- read.csv("data/derived/ablation/strict-output/audit.csv", stringsAsFactors = FALSE)
hint <- read.csv("data/derived/ablation/invariance-hint/primary_contrasts.csv", stringsAsFactors = FALSE)
strict <- read.csv("data/derived/ablation/strict-output/contrasts_mr_all_case.csv", stringsAsFactors = FALSE)
glmm <- read.csv("data/derived/main_native/failure_glmm_effects.csv", stringsAsFactors = FALSE)
repeat_summary <- main_original_repeat_summary(read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE))
pdf_info <- system2("pdfinfo", "paper/tog/main.pdf", stdout = TRUE)
pdf_pages <- as.integer(sub("^Pages:\\s*", "", grep("^Pages:", pdf_info, value = TRUE, useBytes = TRUE)))

checks <- list(
  "Main 36k complete" = sum(main_results$n) == 36000L,
  "Hint 36k complete" = nrow(hint_audit) == 10L && sum(hint_audit$completed) == 36000L && all(hint_audit$missing == 0L),
  "Strict 18k complete" = nrow(strict_audit) == 5L && sum(strict_audit$completed) == 18000L && all(strict_audit$missing == 0L),
  "Qwen headline values" = grepl("96.5\\%", text, fixed = TRUE) && grepl("27.8\\%", text, fixed = TRUE),
  "Sonnet strict values" = grepl("24.08", text, fixed = TRUE) && grepl("4.25\\%", text, fixed = TRUE) && grepl("12.81", text, fixed = TRUE),
  "GLMM legal-action value" = grepl(sprintf("%.3f", glmm$odds_ratio[glmm$term == "legal_action_count"]), text, fixed = TRUE),
  "Hint significant set" = setequal(hint$model_id[hint$p_holm < 0.05], c("qwen25-3b", "deepseek-v4-pro", "claude-sonnet-5.5")),
  "Sonnet strict MR" = abs(strict$estimate[strict$model_id == "claude-sonnet-5.5"] - 0.240833333333333) < 1e-12,
  "Repeat denominator separation" = all(repeat_summary$n_pairs == 600L) &&
    all(repeat_summary$repeat_all_case <= repeat_summary$repeat_conditional + 1e-12) &&
    abs(repeat_summary$repeat_all_case[repeat_summary$model_id == "claude-sonnet-5.5"] - 0.623333333333333) < 1e-12,
  "No missing citation keys" = length(missing_citations) == 0L,
  "No missing reference labels" = length(missing_refs) == 0L,
  "No unfinished markers" = !grepl("TODO|TBD|PLACEHOLDER|FIXME", text),
  "Six figure PDFs" = length(list.files("paper/tog/figures", pattern = "^fig[1-6].*[.]pdf$")) == 6L,
  "Seven generated tables" = length(table_files) == 7L,
  "Single-file manuscript" = !grepl("\\\\input\\{|\\\\bibliography\\{", text),
  "Embedded bibliography" = grepl("\\\\begin\\{thebibliography\\}", text),
  "IEEE journal format" = grepl("^\\\\documentclass\\[journal\\]\\{IEEEtran\\}$", main[1L]),
  "No unsupported unchanged claim" = !grepl("conditional consistency remains unchanged|conditional MR remains unchanged|leaving conditional consistency unchanged|leaving conditional MR unchanged|without changing conditional consistency", text, ignore.case = TRUE, perl = TRUE),
  "At most ten pages" = length(pdf_pages) == 1L && !is.na(pdf_pages) && pdf_pages <= 10L,
  "PDF exists" = file.exists("paper/tog/main.pdf") && file.info("paper/tog/main.pdf")$size > 100000
)
audit <- data.frame(check = names(checks), passed = vapply(checks, isTRUE, logical(1)), stringsAsFactors = FALSE)
write_csv_return(audit, "paper/tog/audit_report.csv")
cat("Citation keys:", length(cite_keys), "; bibliography entries:", length(bib_keys), "\n")
cat("Reference labels:", length(ref_keys), "; unresolved labels:", length(missing_refs), "\n")
cat("Approximate manuscript words:", length(strsplit(text, "[[:space:]]+")[[1L]]), "\n")
print(audit, row.names = FALSE)
if (!all(audit$passed)) stop("Paper audit failed.", call. = FALSE)
