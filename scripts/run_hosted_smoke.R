#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
execute <- "--execute" %in% args
resume <- "--resume" %in% args
retry_incomplete <- "--retry-incomplete" %in% args
max_tokens <- NA_integer_
if ("--max-tokens" %in% args) {
  index <- match("--max-tokens", args)
  if (index == length(args)) stop("--max-tokens needs a value.", call. = FALSE)
  max_tokens <- as.integer(args[index + 1L])
  if (is.na(max_tokens) || max_tokens < 1L) stop("--max-tokens must be positive.", call. = FALSE)
}
flags <- c("--execute", "--resume", "--retry-incomplete", "--max-tokens")
unknown <- setdiff(args[!args %in% c(if (!is.na(max_tokens)) as.character(max_tokens), flags)], flags)
if (length(unknown)) stop("Unknown argument: ", unknown[1L], call. = FALSE)

native_matrix <- read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
full_matrix <- hosted_smoke_matrix(native_matrix)
matrix <- full_matrix
matrix_path <- "data/experiment/hosted_smoke_matrix.csv"
base_checkpoint <- "data/derived/hosted_smoke/checkpoint.jsonl"
combined_checkpoint <- "data/derived/hosted_smoke/combined_checkpoint.jsonl"
source_checkpoint <- if (file.exists(combined_checkpoint)) combined_checkpoint else base_checkpoint
checkpoint_path <- source_checkpoint
if (retry_incomplete) {
  if (!file.exists(source_checkpoint)) stop("No base checkpoint available for retry.", call. = FALSE)
  details <- hosted_smoke_details(source_checkpoint)
  incomplete <- details$status != "completed" | details$parse_status != "ok" |
    is.na(details$response_text) | !nzchar(details$response_text) |
    is.na(details$finish_reason) | details$finish_reason != "stop"
  matrix <- matrix[matrix$request_id %in% details$request_id[incomplete], , drop = FALSE]
  checkpoint_path <- sprintf("data/derived/hosted_smoke_retry%d/checkpoint.jsonl", max_tokens)
  if (is.na(max_tokens)) stop("--retry-incomplete requires --max-tokens N.", call. = FALSE)
}
write_pilot_matrix(full_matrix, matrix_path)
cat("models:", length(unique(matrix$model_id)), "\n")
cat("requests:", nrow(matrix), "\n")
cat("states:", paste(unique(matrix$state_id), collapse = ", "), "\n")

request_options <- if (!is.na(max_tokens)) list(max_tokens = max_tokens) else list()
if (execute && nrow(matrix)) {
  result <- execute_hosted_api(matrix, checkpoint_path, resume = resume,
                               request_options = request_options)
  cat("planned:", result$n_planned, "completed:", result$n_completed,
      "transport/text errors:", result$n_errors, "\n")
}

analysis_checkpoint <- checkpoint_path
if (retry_incomplete && file.exists(checkpoint_path)) {
  source_records <- read_pilot_checkpoint(source_checkpoint)
  retry_records <- read_pilot_checkpoint(checkpoint_path)
  retry_ids <- vapply(retry_records, function(record) record$request_id, character(1))
  combined <- c(source_records[!vapply(source_records, function(record) {
    record$request_id %in% retry_ids
  }, logical(1))], retry_records)
  analysis_checkpoint <- combined_checkpoint
  unlink(analysis_checkpoint)
  append_pilot_checkpoint(combined, analysis_checkpoint)
}

if (file.exists(analysis_checkpoint)) {
  details <- hosted_smoke_details(analysis_checkpoint)
  write_csv_return(details, "data/derived/hosted_smoke/details.csv")
  summary <- do.call(rbind, lapply(split(details, details$model_id), function(x) {
    data.frame(
      model_id = x$model_id[1L], n_calls = nrow(x),
      n_completed = sum(x$status == "completed"), n_parsed = sum(x$parse_status == "ok"),
      n_truncated = sum(!is.na(x$finish_reason) & x$finish_reason == "length"),
      n_empty = sum(is.na(x$response_text) | !nzchar(x$response_text)),
      parse_rate = mean(x$parse_status == "ok"),
      prompt_tokens = sum(x$prompt_tokens, na.rm = TRUE),
      completion_tokens = sum(x$completion_tokens, na.rm = TRUE),
      reasoning_tokens = sum(x$reasoning_tokens, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  }))
  rownames(summary) <- NULL
  write_csv_return(summary, "data/derived/hosted_smoke/summary_by_model.csv")
  completed <- full_matrix[full_matrix$request_id %in% details$request_id[details$status == "completed"], ]
  if (nrow(completed)) {
    results <- checkpoint_to_pilot_results(analysis_checkpoint, completed)
    write_pilot_results(results, "data/derived/hosted_smoke/results.csv")
  }
  print(details[c("model_id", "state_id", "representation", "status", "parse_status",
                  "finish_reason", "completion_tokens")], row.names = FALSE)
}
