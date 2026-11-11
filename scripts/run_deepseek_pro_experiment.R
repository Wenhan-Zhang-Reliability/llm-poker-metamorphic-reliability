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
smoke <- "--smoke" %in% args
calibration <- "--calibration" %in% args
unknown <- setdiff(args, c("--execute", "--resume", "--smoke", "--calibration"))
if (length(unknown)) stop("Unknown argument: ", unknown[1L], call. = FALSE)
if (smoke && calibration) stop("Choose only one of --smoke and --calibration.", call. = FALSE)

native <- read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
full_matrix <- deepseek_native_matrix(native)
write_pilot_matrix(full_matrix, "data/experiment/main_native_deepseek_pro_matrix.csv")
sampled <- readRDS("data/experiment/formal_sampled_states.rds")
calibration_states <- select_main_calibration(sampled)
calibration_ids <- vapply(calibration_states$states, function(state) state$id, character(1))
matrix <- full_matrix[full_matrix$state_id %in% calibration_ids, , drop = FALSE]
checkpoint <- "data/derived/main_native/deepseek-v4-pro/checkpoint.jsonl"
if (smoke) {
  smoke_ids <- c("preflop-0003", "postflop-0001")
  matrix <- full_matrix[full_matrix$state_id %in% smoke_ids & full_matrix$repeat_index == 1L, ]
  checkpoint <- "data/derived/deepseek_pro_smoke/checkpoint.jsonl"
} else if (!calibration) {
  matrix <- full_matrix
}
cat("model: deepseek-v4-pro\nstates:", length(unique(matrix$state_id)),
    "requests:", nrow(matrix), "\n")

if (execute) {
  result <- execute_deepseek_pilot(matrix, checkpoint, resume = resume,
                                   model_id = "deepseek-v4-pro", max_tokens = 32L,
                                   thinking_type = "disabled")
  cat("planned:", result$n_planned, "completed:", result$n_completed,
      "errors:", result$n_errors, "\n")
}

if (file.exists(checkpoint)) {
  details <- hosted_smoke_details(checkpoint)
  output_dir <- dirname(checkpoint)
  write_csv_return(details, file.path(output_dir, "details.csv"))
  mismatches <- main_model_mismatches(details)
  if (nrow(mismatches)) stop("DeepSeek Pro model/routing mismatch.", call. = FALSE)
  completed <- matrix[matrix$request_id %in% details$request_id[details$status == "completed"], ]
  if (nrow(completed)) {
    results <- checkpoint_to_pilot_results(checkpoint, completed)
    write_pilot_results(results, file.path(output_dir, "results.csv"))
  }
  usage <- main_usage_summary(details)
  prompt_miss <- pmax(usage$prompt_tokens - usage$cached_tokens, 0)
  usage$off_peak_usd <- (prompt_miss * 0.66 + usage$cached_tokens * 0.022 +
                          usage$completion_tokens * 1.98) / 1e6
  usage$peak_usd <- (prompt_miss * 1.32 + usage$cached_tokens * 0.044 +
                      usage$completion_tokens * 3.96) / 1e6
  usage$projected_full_off_peak_usd <- usage$off_peak_usd * 3600 / usage$n_calls
  usage$projected_full_peak_usd <- usage$peak_usd * 3600 / usage$n_calls
  write_csv_return(usage, file.path(output_dir, "usage.csv"))
  print(usage[c("model_id", "n_calls", "n_completed", "n_parsed", "n_truncated", "n_empty",
                "prompt_tokens", "completion_tokens", "off_peak_usd", "peak_usd",
                "projected_full_off_peak_usd", "projected_full_peak_usd")], row.names = FALSE)
}
