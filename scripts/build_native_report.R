.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)
`%||%` <- function(x, y) if (is.null(x)) y else x

formal_matrix <- utils::read.csv("data/experiment/formal_matrix.csv", stringsAsFactors = FALSE)
native_matrix <- utils::read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
canonical <- utils::read.csv("data/derived/formal/combined_results.csv", stringsAsFactors = FALSE)
canonical$prompt_family <- "canonical-compact"
local_matrix <- native_matrix[native_matrix$model_id != "deepseek-flash", , drop = FALSE]
api_matrix <- native_matrix[native_matrix$model_id == "deepseek-flash", , drop = FALSE]
local_checkpoint <- "data/derived/formal_native/checkpoint.jsonl"
api_checkpoint <- "data/derived/formal_native_deepseek/checkpoint.jsonl"
if (length(completed_request_ids(local_checkpoint)) < nrow(local_matrix) ||
    length(completed_request_ids(api_checkpoint)) < nrow(api_matrix)) {
  stop("Native experiment is incomplete.", call. = FALSE)
}
native_local <- checkpoint_to_pilot_results(local_checkpoint, local_matrix)
native_api <- checkpoint_to_pilot_results(api_checkpoint, api_matrix)
native <- rbind(native_local, native_api)
combined <- rbind(canonical, native)
write_csv_return(native, "data/derived/formal_native/combined_native_results.csv")
write_csv_return(combined, "data/derived/formal_native/combined_canonical_native_results.csv")

summarize_family <- function(results) {
  do.call(rbind, lapply(split(results, interaction(results$prompt_family, results$model_id,
                                                   results$representation, drop = TRUE)), function(x) {
    success <- x$parse_status == "ok"
    data.frame(
      prompt_family = x$prompt_family[1L],
      model_id = x$model_id[1L],
      representation = x$representation[1L],
      n = nrow(x),
      n_states = length(unique(x$state_id)),
      label_agreement = mean(as.numeric(x$label_agreement), na.rm = TRUE),
      mr_consistent = mean(as.numeric(x$mr_consistent), na.rm = TRUE),
      parse_failure_rate = mean(!success),
      stringsAsFactors = FALSE
    )
  }))
}
family_summary <- summarize_family(combined)
write_csv_return(family_summary, "data/derived/formal_native/family_summary.csv")
native_bootstrap_label <- cluster_bootstrap_pilot(native, n_boot = 1000, metric = "label_agreement")
native_bootstrap_mr <- cluster_bootstrap_pilot(native, n_boot = 1000, metric = "mr_consistent")
write_csv_return(native_bootstrap_label, "data/derived/formal_native/native_bootstrap_label.csv")
write_csv_return(native_bootstrap_mr, "data/derived/formal_native/native_bootstrap_mr.csv")
native_variance_label <- fit_variance_decomposition(native, "label_agreement")
native_variance_mr <- fit_variance_decomposition(native, "mr_consistent")
native_variance <- rbind(native_variance_label, native_variance_mr)
write_csv_return(native_variance, "data/derived/formal_native/native_variance_components.csv")

paired <- do.call(rbind, lapply(split(seq_len(nrow(combined)), paste(combined$state_id, combined$model_id,
                                                                    combined$representation, combined$repeat_index,
                                                                    sep = "\r")), function(indices) {
  canonical_index <- indices[combined$prompt_family[indices] == "canonical-compact"]
  native_index <- indices[combined$prompt_family[indices] == "pokerbench-native"]
  if (!length(canonical_index) || !length(native_index)) return(NULL)
  canonical_index <- canonical_index[1L]
  native_index <- native_index[1L]
  data.frame(
    model_id = combined$model_id[native_index],
    representation = combined$representation[native_index],
    delta_label_agreement = as.numeric(combined$label_agreement[native_index]) -
      as.numeric(combined$label_agreement[canonical_index]),
    canonical_parse_ok = combined$parse_status[canonical_index] == "ok",
    native_parse_ok = combined$parse_status[native_index] == "ok",
    stringsAsFactors = FALSE
  )
}))
paired_summary <- aggregate(delta_label_agreement ~ model_id + representation, paired,
                            FUN = function(x) c(n = length(x), mean = mean(x)))
paired_summary <- data.frame(
  model_id = paired_summary$model_id,
  representation = paired_summary$representation,
  n = paired_summary$delta_label_agreement[, "n"],
  mean_delta_native_minus_canonical = paired_summary$delta_label_agreement[, "mean"]
)
write_csv_return(paired_summary, "data/derived/formal_native/paired_prompt_family_delta.csv")

api_records <- read_pilot_checkpoint(api_checkpoint)
usage <- do.call(rbind, lapply(api_records, function(record) {
  x <- record$response$usage
  data.frame(
    prompt_tokens = x$prompt_tokens %||% 0,
    completion_tokens = x$completion_tokens %||% 0,
    prompt_cache_hit_tokens = x$prompt_cache_hit_tokens %||% 0,
    prompt_cache_miss_tokens = x$prompt_cache_miss_tokens %||% 0
  )
}))
usage_summary <- data.frame(
  requests = nrow(usage),
  prompt_tokens = sum(usage$prompt_tokens),
  completion_tokens = sum(usage$completion_tokens),
  prompt_cache_hit_tokens = sum(usage$prompt_cache_hit_tokens),
  prompt_cache_miss_tokens = sum(usage$prompt_cache_miss_tokens),
  off_peak_usd = sum(usage$prompt_cache_miss_tokens) * 0.15 / 1e6 +
    sum(usage$prompt_cache_hit_tokens) * 0.003 / 1e6 +
    sum(usage$completion_tokens) * 0.60 / 1e6,
  peak_usd = sum(usage$prompt_cache_miss_tokens) * 0.30 / 1e6 +
    sum(usage$prompt_cache_hit_tokens) * 0.006 / 1e6 +
    sum(usage$completion_tokens) * 1.20 / 1e6
)
usage_summary$off_peak_cny_at_7_1 <- usage_summary$off_peak_usd * 7.1
usage_summary$peak_cny_at_7_1 <- usage_summary$peak_usd * 7.1
write_csv_return(usage_summary, "data/derived/formal_native/deepseek_usage_cost.csv")

native_label_state_model <- native_variance$percent[
  native_variance$outcome == "label_agreement" & native_variance$grp == "state_id:model_id"
][1]
native_mr_state_model <- native_variance$percent[
  native_variance$outcome == "mr_consistent" & native_variance$grp == "state_id:model_id"
][1]
native_mr_residual <- native_variance$percent[
  native_variance$outcome == "mr_consistent" & native_variance$grp == "Residual"
][1]
lines <- c(
  "# PokerBench-style Native Prompt 对照报告",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 设计",
  "",
  "- 600 个正式状态 × 5 个模型 × 3 种原生表示 × 2 次重复，共 18,000 次新增调用。",
  "- 原生表示：PokerBench-style original、suits、chips；既有 JSON 结果不重复运行。",
  "- 主结果是 label agreement、MR consistency、解析失败率及 native-canonical 配对差异。",
  "",
  "## 主要发现",
  "",
  sprintf("- PokerBench-style Prompt 对 label agreement 的配对影响从 %.3f 到 %.3f，说明它不是普遍改善，而是明显的模型×Prompt 交互。",
          min(paired_summary$mean_delta_native_minus_canonical),
          max(paired_summary$mean_delta_native_minus_canonical)),
  sprintf("- DeepSeek 在 native Prompt 下提高 %.3f–%.3f，而 Qwen2.5-3B 下降 %.3f–%.3f；同一 Prompt 可以对不同模型产生相反影响。",
          min(paired_summary$mean_delta_native_minus_canonical[paired_summary$model_id == "deepseek-flash"]),
          max(paired_summary$mean_delta_native_minus_canonical[paired_summary$model_id == "deepseek-flash"]),
          abs(max(paired_summary$mean_delta_native_minus_canonical[paired_summary$model_id == "qwen25-3b"])),
          abs(min(paired_summary$mean_delta_native_minus_canonical[paired_summary$model_id == "qwen25-3b"]))),
  sprintf("- Qwen2.5-1.5B 的 original 解析失败率从 %.1f%% 降到 %.1f%%，说明此前 compact Prompt 中很大一部分失败是接口问题。",
          100 * family_summary$parse_failure_rate[family_summary$prompt_family == "canonical-compact" & family_summary$model_id == "qwen25-1.5b" & family_summary$representation == "original"],
          100 * family_summary$parse_failure_rate[family_summary$prompt_family == "pokerbench-native" & family_summary$model_id == "qwen25-1.5b" & family_summary$representation == "original"]),
  sprintf("- Native 下 state×model 对 label agreement 解释约 %.1f%% 方差；对 MR consistency 约 %.1f%%，残差约 %.1f%%。",
          native_label_state_model, native_mr_state_model, native_mr_residual),
  "",
  "## Native DeepSeek 实际用量与费用",
  "",
  knitr::kable(usage_summary, format = "markdown", digits = 6),
  "",
  "## 按 Prompt 家族、模型与表示的摘要",
  "",
  knitr::kable(family_summary, format = "markdown", digits = 3),
  "",
  "## Native 配对差异：native - canonical",
  "",
  knitr::kable(paired_summary, format = "markdown", digits = 3),
  "",
  "## Native cluster bootstrap：label agreement",
  "",
  knitr::kable(native_bootstrap_label, format = "markdown", digits = 3),
  "",
  "## Native cluster bootstrap：MR consistency",
  "",
  knitr::kable(native_bootstrap_mr, format = "markdown", digits = 3),
  "",
  "## Native 方差分解",
  "",
  knitr::kable(native_variance, format = "markdown", digits = 3),
  "",
  "## 解释边界",
  "",
  "- Native 实验用于检验 canonical-compact 结果是否依赖自定义接口；它不声称复现 PokerBench 原论文的 five-shot 协议。",
  "- 现有结果仍无 Solver EV；label agreement 是优势动作标签一致性。",
  "- 若 native 与 canonical 结论方向不一致，优先按 prompt family 分层解释，而不是简单合并。"
)
writeLines(lines, "reports/native_prompt_report.md", useBytes = TRUE)
cat("reports/native_prompt_report.md\n")
