#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

tex_path <- "paper/ist/main.tex"
tex <- paste(readLines(tex_path, warn = FALSE), collapse = "\n")
expect_main <- function(value) {
  if (!grepl(value, tex, fixed = TRUE)) stop("Missing or stale manuscript value: ", value, call. = FALSE)
}
expect_close <- function(actual, expected, tolerance = 1e-8, label = "") {
  if (length(actual) != 1L || is.na(actual) || abs(actual - expected) > tolerance) {
    stop("Numeric audit failed for ", label, ": ", actual, " != ", expected, call. = FALSE)
  }
}

for (command in c("pdflatex", "pdfinfo", "pdftoppm", "pdftotext", "zip")) {
  if (!nzchar(Sys.which(command))) stop("Required command is unavailable: ", command, call. = FALSE)
}

compile_main <- function(directory, prefix = "main") {
  old <- setwd(directory)
  on.exit(setwd(old), add = TRUE)
  for (i in 1:3) {
    log <- paste0(prefix, "-pass-", i, ".log")
    status <- system2("pdflatex", c("-interaction=nonstopmode", "-halt-on-error", "main.tex"),
                      stdout = log, stderr = log)
    if (!identical(status, 0L)) stop("pdflatex failed in ", directory, " pass ", i, call. = FALSE)
  }
  log <- paste(readLines(paste0(prefix, "-pass-3.log"), warn = FALSE), collapse = "\n")
  if (grepl("undefined citations|undefined references|Citation.*undefined|Reference.*undefined", log,
            ignore.case = TRUE, perl = TRUE)) {
    stop("Undefined citations or references in ", directory, call. = FALSE)
  }
  overfull <- regmatches(log, gregexpr("Overfull \\\\hbox \\([0-9.]+pt", log, perl = TRUE))[[1L]]
  values <- as.numeric(sub("Overfull \\\\hbox \\(([0-9.]+)pt.*", "\\1", overfull, perl = TRUE))
  bad <- values[is.finite(values) & values > 5]
  if (length(bad)) stop("Overfull hbox above 5 pt: ", paste(bad, collapse = ", "), call. = FALSE)
  if (!file.exists("main.pdf") || file.info("main.pdf")$size < 1000L) stop("Invalid PDF in ", directory, call. = FALSE)
  list(overfull = values, log = log)
}

abstract <- sub("(?s).*\\\\begin\\{abstract\\}(.*)\\\\end\\{abstract\\}.*", "\\1", tex, perl = TRUE)
headings <- c("Context", "Objective", "Method", "Results", "Conclusion")
for (heading in headings) expect_main(paste0("\\textbf{", heading, ":}"))
expect_main("\\begin{tabular}{lllrrrrr}")
abstract_words <- abstract
abstract_words <- gsub("\\\\noindent", " ", abstract_words, fixed = TRUE)
abstract_words <- gsub("\\\\textbf\\{([^}]*)\\}", "\\1", abstract_words, perl = TRUE)
abstract_words <- gsub("\\$[^$]*\\$", " X ", abstract_words, perl = TRUE)
abstract_words <- gsub("\\\\[a-zA-Z]+\\*?(\\[[^]]*\\])?", " ", abstract_words, perl = TRUE)
abstract_words <- gsub("[{}\\\\%]", " ", abstract_words, perl = TRUE)
abstract_words <- gsub("[^[:alnum:][:space:]_.+-]", " ", abstract_words, perl = TRUE)
abstract_words <- strsplit(trimws(abstract_words), "[[:space:]]+")[[1L]]
abstract_count <- length(abstract_words)
if (abstract_count < 195L || abstract_count > 215L) {
  stop("Abstract must contain 195-215 words after polishing: ", abstract_count, call. = FALSE)
}

highlights <- readLines("paper/ist/highlights.txt", warn = FALSE)
highlights <- highlights[nzchar(trimws(highlights))]
highlight_counts <- nchar(highlights, type = "chars")
if (length(highlights) < 3L || length(highlights) > 5L || any(highlight_counts > 85L)) {
  stop("Highlights violate count or 85-character limit: ", paste(highlight_counts, collapse = ", "), call. = FALSE)
}

public_repo <- "https://github.com/Wenhan-Zhang-Reliability/llm-poker-metamorphic-reliability"
expect_main(public_repo)
if (grepl("anonymous.4open.science", tex, fixed = TRUE)) {
  stop("Anonymous repository URL remains in the IST manuscript.", call. = FALSE)
}
for (label in c("related-positioning", "running-example", "triage-matrix")) {
  expect_main(paste0("\\label{tab:", label, "}"))
}
expect_main("postflop-4495")
expect_main("Call and fold")
expect_main("102 newly ambiguous")
expect_main("29 valid flips")
expect_main("44 flips")
expect_main("189 move from wrong to right and 137 from right to wrong")
expect_main("Raise to 244 chips")

corpus <- read.csv("data/derived/revision/ist_corpus_summary.csv", stringsAsFactors = FALSE)
expect_close(sum(corpus$decisions), 157200, label = "corpus total")
expect_main("157,200")
expect_main("36,000 primary blind-native")
expect_main("42,000 interface/serialization")
expect_main("7,200 state-interleaved multi-transformation")

main_metrics <- read.csv("data/derived/revision/main_metrics_with_ci.csv", stringsAsFactors = FALSE)
models <- unique(main_metrics$model_id[main_metrics$representation == "pooled"])
for (model in models) {
  get <- function(metric, field) main_metrics[[field]][main_metrics$model_id == model &
    main_metrics$representation == "pooled" & main_metrics$metric == metric][1L]
  label <- sprintf("%.1f [%.1f, %.1f]", 100 * get("label_agreement", "estimate"),
                   100 * get("label_agreement", "ci_lower"), 100 * get("label_agreement", "ci_upper"))
  mr <- sprintf("%.1f [%.1f, %.1f]", 100 * get("mr_all_case", "estimate"),
                100 * get("mr_all_case", "ci_lower"), 100 * get("mr_all_case", "ci_upper"))
  expect_main(label)
  expect_main(mr)
}
expect_main("96.5\\% all-case metamorphic consistency but 27.8\\% label agreement")
expect_main("90.8\\% conditional consistency but 57.8\\% all-case consistency")

family <- read.csv("data/derived/revision/family_contrasts_aligned.csv", stringsAsFactors = FALSE)
haiku <- family[family$model_a == "claude-haiku-5.5" & family$model_b == "claude-sonnet-5.5", ]
expect_close(haiku$estimate[haiku$metric == "mr_all_case"], 0.211666666666667, label = "Haiku MR")
expect_close(haiku$estimate[haiku$metric == "mr_consistent" & haiku$mode == "common"], -0.0948275862068965,
             label = "Haiku common conditional")
expect_main("+21.17")
expect_main("-9.48")
expect_main("-10.95")

glm <- read.csv("data/derived/revision/failure_glm_decomposed.csv", stringsAsFactors = FALSE)
expected_glm <- c(
  "1.950 [1.661, 2.290]", "1.644 [1.482, 1.824]", "3.837 [2.841, 5.181]",
  "0.638 [0.525, 0.775]", "3.727 [2.753, 5.047]", "0.831 [0.685, 1.009]"
)
for (value in expected_glm) expect_main(value)
expect_close(glm$odds_ratio[!glm$extended & glm$outcome == "protocol_failure" & glm$cluster_type == "state" &
  glm$term == "evaluation_atPreflop"], 3.83669183470868, label = "Preflop protocol OR")
expect_main("1.000 [0.920, 1.087]")
expect_main("1.010 [0.941, 1.085]")

actions <- read.csv("data/derived/revision/action_by_legal_config.csv", stringsAsFactors = FALSE)
qwen <- actions[actions$model_id == "qwen25-3b" & actions$has_bet_raise, ]
expect_close(sum(qwen$n[qwen$action_class == "bet_or_raise"]), 1009, label = "Qwen lock-in")
expect_main("1,009 of 1,009")
expect_main("386")
expect_main("571")

strict <- read.csv("data/derived/revision/strict_contrasts_aligned.csv", stringsAsFactors = FALSE)
expect_close(strict$estimate[strict$model_id == "gpt-6-luna" & strict$metric == "mr_all_case"], -0.10125,
             label = "Luna deferred strict")
expect_close(strict$estimate[strict$model_id == "gpt-6-sol" & strict$metric == "mr_all_case"], -0.105,
             label = "Sol deferred strict")
expect_main("not causal strict-output estimates")
quadrants <- read.csv("data/derived/revision/intervention_valid_quadrants.csv", stringsAsFactors = FALSE)
sonnet <- quadrants[quadrants$condition == "strict-output" & quadrants$model_id == "claude-sonnet-5.5", ]
expect_close(sonnet$n[sonnet$quadrant == "both_valid"], 1482, label = "Sonnet both valid")
expect_close(sonnet$n[sonnet$quadrant == "rescued_by_treatment"], 751, label = "Sonnet rescued")
expect_close(sonnet$conditional_mr[sonnet$quadrant == "both_valid"], -0.00472334682860999,
             label = "Sonnet common-valid")
expect_main("90.62\\% to 90.15\\%")
expect_main("83.62\\%")

interface <- read.csv("data/derived/revision/interface_serialization_contrasts.csv", stringsAsFactors = FALSE)
expect_close(interface$estimate[interface$model_id == "qwen25-1.5b" &
  interface$comparison == "native-minus-compact" & interface$representation == "pooled_mr" &
  interface$metric == "protocol_failure"], -0.724583333333333, label = "Qwen 1.5B interface")
interface_summary <- read.csv("data/derived/revision/interface_serialization_summary.csv", stringsAsFactors = FALSE)
for (model in c("qwen25-1.5b", "qwen25-3b", "gemma2-2b", "deepseek-flash")) {
  value <- interface_summary$estimate[interface_summary$model_id == model &
    interface_summary$representation == "json" & interface_summary$metric == "mr_conditional"]
  expect_main(sprintf("%.2f\\%%", 100 * value))
}
expect_close(interface_summary$estimate[interface_summary$model_id == "qwen25-0.5b" &
  interface_summary$representation == "json" & interface_summary$metric == "protocol_failure"], 1,
  label = "Qwen 0.5B JSON")

serving <- read.csv("data/derived/revision/serving_drift_audit.csv", stringsAsFactors = FALSE)
expected_reasoning <- c(562, 279, 99, 91, 78)
for (value in expected_reasoning) expect_main(as.character(value))
calibration <- read.csv("data/derived/revision/calibration_vs_complement.csv", stringsAsFactors = FALSE)
significant <- calibration[calibration$treatment_effect & calibration$p_holm < 0.05, ]
expect_close(nrow(significant), 1, label = "Calibration Holm significant count")
expect_close(significant$p_holm, 0.000999900009999, label = "K3.1 hint calibration Holm")
expect_main("Holm $p=0.0730$")

tri <- read.csv("data/derived/revision/cross_occasion_drift_triangulation.csv", stringsAsFactors = FALSE)
sol_oct <- tri$estimate[tri$model_id == "gpt-6-sol" & tri$occasion == "oct_blind_native" &
  tri$metric == "mr_all_case" & tri$representation == "pooled_suits_chips"]
sol_dec <- tri$estimate[tri$model_id == "gpt-6-sol" & tri$occasion == "dec_blind_native_2b" &
  tri$metric == "mr_all_case" & tri$representation == "pooled_suits_chips"]
sol_strict <- tri$estimate[tri$model_id == "gpt-6-sol" & tri$occasion == "strict_output" &
  tri$metric == "mr_all_case" & tri$representation == "pooled_suits_chips"]
expect_close(sol_oct, 0.9125, label = "Sol October MR")
expect_close(sol_dec, 0.85, label = "Sol December MR")
expect_close(sol_strict, 0.839583333333333, label = "Sol strict MR")
contrasts <- read.csv("data/derived/revision/cross_occasion_drift_contrasts.csv", stringsAsFactors = FALSE)
drift <- contrasts[contrasts$model_id == "gpt-6-sol" & contrasts$metric == "mr_all_case" &
  contrasts$comparison == "dec_blind_2b_minus_oct_blind", ]
same_day <- contrasts[contrasts$model_id == "gpt-6-sol" & contrasts$metric == "mr_all_case" &
  contrasts$comparison == "strict_minus_dec_blind_2b", ]
expect_close(drift$estimate, -0.0625, label = "Sol seven-week drift")
expect_close(same_day$estimate, -0.0104166666666667, label = "Sol same-day strict")
expect_main("-6.25")
expect_main("-1.04")
expect_main("Holm $p=0.0270$")
expect_main("Holm $p=1.0000$")

telemetry <- read.csv("data/derived/revision/deferred_cohort_telemetry_drift.csv", stringsAsFactors = FALSE)
luna_cache <- telemetry$difference[telemetry$model_id == "gpt-6-luna" & telemetry$metric == "cached_tokens_mean"]
expect_close(luna_cache, 3511.49860956618, label = "Luna cached prompt")
expect_main("3,511.5")
kimi_reason <- telemetry[telemetry$model_id == "kimi-for-coding" & telemetry$metric == "reasoning_median", ]
expect_close(kimi_reason$oct_blind, 496, label = "Kimi October reasoning")
expect_close(kimi_reason$dec_strict, 204, label = "Kimi December reasoning")

sensitivity <- read.csv("data/derived/revision/sensitivity/summary_by_model_representation.csv", stringsAsFactors = FALSE)
for (value in c(41.25, 54.17, 90.00, 12.08, 18.33)) expect_main(sprintf("%.2f", value))
transformation_contrasts <- read.csv("data/derived/revision/sensitivity/transformation_contrasts.csv", stringsAsFactors = FALSE)
flash_suits <- transformation_contrasts[transformation_contrasts$model_id == "deepseek-flash" &
  transformation_contrasts$comparison == "suits_swap-suits_cycle3" &
  transformation_contrasts$metric == "mr_all_case", ]
expect_close(flash_suits$estimate, -0.0541666666666667, label = "Flash suit contrast")
expect_main("Holm $p=0.0220$")

sens_results <- read.csv("data/derived/revision/sensitivity/results.csv", stringsAsFactors = FALSE)
gemma_action <- sens_results[sens_results$model_id == "gemma2-2b" &
  sens_results$representation == "action_order_rev", ]
gemma_original <- sens_results[sens_results$model_id == "gemma2-2b" &
  sens_results$representation == "original", ]
expect_close(sum(gemma_action$parse_status == "ambiguous"), 102, label = "Gemma new ambiguous")
expect_close(sum(gemma_original$parse_status == "ambiguous"), 28, label = "Gemma original ambiguous")
for (model in c("qwen25-3b", "deepseek-v4-pro")) {
  flips <- sens_results$model_id == model & sens_results$representation == "action_order_rev" &
    !is.na(sens_results$mr_consistent) & sens_results$mr_consistent == 0
  expect_close(sum(flips), if (model == "qwen25-3b") 29 else 44,
               label = paste(model, "action-order flips"))
}
formal <- read.csv("data/derived/formal/combined_results.csv", stringsAsFactors = FALSE)
original_json <- formal[formal$model_id == "deepseek-flash" & formal$representation == "original", ]
json <- formal[formal$model_id == "deepseek-flash" & formal$representation == "json", ]
keys <- c("state_id", "repeat_index")
paired <- merge(original_json[c(keys, "parsed_action", "label_agreement")],
                json[c(keys, "parsed_action", "label_agreement")], by = keys,
                suffixes = c("_original", "_json"))
expect_close(sum(!paired$label_agreement_original & paired$label_agreement_json), 189,
             label = "JSON wrong to right")
expect_close(sum(paired$label_agreement_original & !paired$label_agreement_json), 137,
             label = "JSON right to wrong")
same_action <- mapply(actions_equal, paired$parsed_action_original, paired$parsed_action_json)
expect_close(sum(!same_action), 376, label = "JSON changed actions")

for (stale in c("0.810", "3.622", "90,000")) {
  if (grepl(stale, tex, fixed = TRUE)) stop("Stale numeric value found: ", stale, call. = FALSE)
}
if (grepl("\\BIBentry", tex, fixed = TRUE) || grepl("\\input{", tex, fixed = TRUE) ||
    grepl("\\bibliography{", tex, fixed = TRUE)) {
  stop("External bibliography/input dependency or IEEE macro found.", call. = FALSE)
}
ent_lines <- grep("Entertainment Computing", readLines(tex_path, warn = FALSE), fixed = TRUE)
if (length(ent_lines) != 1L) stop("Unexpected Entertainment Computing mentions in IST manuscript.", call. = FALSE)
tex_lines <- readLines(tex_path, warn = FALSE)
if (!grepl("Li2025GameAgentReview", tex_lines[ent_lines - 1L], fixed = TRUE)) {
  stop("Entertainment Computing is only allowed in Li2025GameAgentReview bibliography.", call. = FALSE)
}

citations <- regmatches(tex, gregexpr("\\\\cite\\{[^}]+\\}", tex, perl = TRUE))[[1L]]
citation_keys <- unique(unlist(lapply(citations, function(x) {
  strsplit(gsub("\\\\cite\\{|\\}", "", x, perl = TRUE), ",", fixed = TRUE)[[1L]]
})))
bib_keys <- regmatches(tex, gregexpr("\\\\bibitem\\{[^}]+\\}", tex, perl = TRUE))[[1L]]
bib_keys <- gsub("\\\\bibitem\\{|\\}", "", bib_keys, perl = TRUE)
if (!setequal(citation_keys, bib_keys) || length(bib_keys) != 38L) {
  stop("Citation/bibliography mismatch or unexpected reference count.", call. = FALSE)
}

figures <- file.path("paper/ist/figures", paste0("fig", 1:6, c(
  "_framework_triage", "_mr_label_ci", "_failure_and_state_drivers",
  "_interventions_and_sonnet_quadrants", "_serving_drift", "_sensitivity_multitransform"), ".pdf"))
required_files <- c(figures, "paper/ist/graphical_abstract.pdf", "paper/ist/graphical_abstract.png",
                    "paper/ist/highlights.txt", "paper/ist/cover_letter.txt")
if (!all(file.exists(required_files))) stop("Missing figure or submission extra.", call. = FALSE)

compiled <- compile_main(file.path(root, "paper/ist"), prefix = "main")
page_info <- system2("pdfinfo", shQuote(file.path(root, "paper/ist/main.pdf")), stdout = TRUE)
page_info <- iconv(page_info, from = "", to = "ASCII", sub = "")
pages <- as.integer(sub("Pages:[[:space:]]+", "", page_info[grepl("^Pages:", page_info)]))
if (length(pages) != 1L || is.na(pages)) stop("Could not determine PDF page count.", call. = FALSE)
page1_text <- system2("pdftotext", c("-f", "1", "-l", "1", shQuote(file.path(root, "paper/ist/main.pdf")), "-"),
                      stdout = TRUE)
page1_text <- paste(page1_text, collapse = "\n")
if (!grepl("Keywords:", page1_text, fixed = TRUE) || !grepl("Conclusion:", page1_text, fixed = TRUE)) {
  stop("Structured abstract and keywords do not fit on page 1.", call. = FALSE)
}
preview <- file.path(root, "paper/ist/preview")
dir.create(preview, recursive = TRUE, showWarnings = FALSE)
old_pages <- list.files(preview, pattern = "^page-[0-9]+[.]png$", full.names = TRUE)
unlink(old_pages)
status <- system2("pdftoppm", c("-png", "-r", "120", shQuote(file.path(root, "paper/ist/main.pdf")),
                                shQuote(file.path(preview, "page"))), stdout = TRUE, stderr = TRUE)
status_code <- attr(status, "status")
if (!is.null(status_code) && status_code != 0L) stop("pdftoppm failed: ", paste(status, collapse = "\n"), call. = FALSE)
rendered <- list.files(preview, pattern = "^page-[0-9]+[.]png$", full.names = TRUE)
if (length(rendered) != pages) stop("Rendered page count mismatch.", call. = FALSE)

submission_dir <- file.path(root, "paper/ist/submission")
dir.create(submission_dir, recursive = TRUE, showWarnings = FALSE)
zip_path <- file.path(submission_dir, "IST_submission.zip")
unlink(zip_path)
staging <- file.path(tempdir(), "ist_submission_staging")
extract_dir <- file.path(tempdir(), "ist_submission_extract")
unlink(c(staging, extract_dir), recursive = TRUE, force = TRUE)
dir.create(file.path(staging, "figures"), recursive = TRUE, showWarnings = FALSE)
for (file in c("main.tex", "highlights.txt", "cover_letter.txt", "graphical_abstract.pdf", "graphical_abstract.png")) {
  file.copy(file.path(root, "paper/ist", file), file.path(staging, file), overwrite = TRUE)
}
for (file in figures) file.copy(file, file.path(staging, "figures", basename(file)), overwrite = TRUE)
old <- setwd(staging)
utils::zip(zip_path, files = c("main.tex", "highlights.txt", "cover_letter.txt",
                               "graphical_abstract.pdf", "graphical_abstract.png",
                               file.path("figures", basename(figures))))
setwd(old)
zip_list <- utils::unzip(zip_path, list = TRUE)
if (any(grepl("phase3_brief|compile-|\\.log$|\\.aux$|main\\.pdf$", zip_list$Name, perl = TRUE))) {
  stop("Submission zip contains a prohibited or temporary file.", call. = FALSE)
}
dir.create(extract_dir, recursive = TRUE, showWarnings = FALSE)
utils::unzip(zip_path, exdir = extract_dir)
compiled_zip <- compile_main(extract_dir, prefix = "main")
if (!file.exists(file.path(extract_dir, "main.pdf"))) stop("Fresh-directory zip compilation failed.", call. = FALSE)

summary_lines <- c(
  paste0("Abstract words: ", abstract_count),
  paste0("Highlight characters: ", paste(highlight_counts, collapse = ", ")),
  paste0("PDF pages: ", pages),
  paste0("Overfull boxes above 5 pt: ", sum(compiled$overfull > 5)),
  paste0("Fresh zip compile overfull boxes above 5 pt: ", sum(compiled_zip$overfull > 5)),
  paste0("Sol Dec-minus-Oct pooled MR: ", sprintf("%.8f", drift$estimate)),
  paste0("Sol same-day strict-minus-Dec pooled MR: ", sprintf("%.8f", same_day$estimate)),
  paste0("Sol naive strict-minus-Oct pooled MR: ", sprintf("%.8f", drift$estimate + same_day$estimate)),
  paste0("Zip files: ", nrow(zip_list)),
  "Numeric, citation, rendering, and fresh-directory compilation audits passed."
)
writeLines(summary_lines, "paper/ist/audit_summary.txt", useBytes = TRUE)
cat(paste(summary_lines, collapse = "\n"), "\n")
