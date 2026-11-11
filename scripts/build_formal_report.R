.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)
`%||%` <- function(x, y) if (is.null(x)) y else x

formal_matrix <- utils::read.csv("data/experiment/formal_matrix.csv", stringsAsFactors = FALSE)
local_matrix <- formal_matrix[formal_matrix$model_id != "deepseek-flash", , drop = FALSE]
api_matrix <- formal_matrix[formal_matrix$model_id == "deepseek-flash", , drop = FALSE]
local_checkpoint <- "data/derived/formal/checkpoint.jsonl"
api_checkpoint <- "data/derived/formal_deepseek/checkpoint.jsonl"
local_completed <- completed_request_ids(local_checkpoint)
api_completed <- completed_request_ids(api_checkpoint)
if (length(local_completed) < nrow(local_matrix) || length(api_completed) < nrow(api_matrix)) {
  stop("Formal experiment is incomplete: local ", length(local_completed), "/", nrow(local_matrix),
       "; deepseek ", length(api_completed), "/", nrow(api_matrix), call. = FALSE)
}

local_results <- checkpoint_to_pilot_results(local_checkpoint, local_matrix)
api_results <- checkpoint_to_pilot_results(api_checkpoint, api_matrix)
results <- rbind(local_results, api_results)
write_csv_return(results, "data/derived/formal/combined_results.csv")
summary <- summarize_pilot_results(results)
write_csv_return(summary, "data/derived/formal/summary_by_model_representation.csv")
bootstrap_label <- cluster_bootstrap_pilot(results, n_boot = 1000, metric = "label_agreement")
bootstrap_mr <- cluster_bootstrap_pilot(results, n_boot = 1000, metric = "mr_consistent")
write_csv_return(bootstrap_label, "data/derived/formal/bootstrap_label_agreement.csv")
write_csv_return(bootstrap_mr, "data/derived/formal/bootstrap_mr_consistent.csv")
variance_label <- fit_variance_decomposition(results, "label_agreement")
variance_mr <- fit_variance_decomposition(results, "mr_consistent")
variance_components <- rbind(variance_label, variance_mr)
write_csv_return(variance_components, "data/derived/formal/variance_components.csv")

strata <- do.call(rbind, lapply(split(results, interaction(
  results$model_id, results$representation, results$phase, results$evaluation_at,
  drop = TRUE
)), function(x) {
  data.frame(
    model_id = x$model_id[1L],
    representation = x$representation[1L],
    phase = x$phase[1L],
    evaluation_at = x$evaluation_at[1L],
    n = nrow(x),
    label_agreement_mean = mean(as.numeric(x$label_agreement), na.rm = TRUE),
    mr_consistent_mean = mean(as.numeric(x$mr_consistent), na.rm = TRUE),
    parse_success_rate = mean(as.numeric(x$legal), na.rm = TRUE),
    stringsAsFactors = FALSE
  )
}))
rownames(strata) <- NULL
write_csv_return(strata, "data/derived/formal/stratified_summary.csv")

records <- read_pilot_checkpoint(api_checkpoint)
usage_rows <- lapply(records, function(record) {
  usage <- record$response$usage
  data.frame(
    prompt_tokens = usage$prompt_tokens %||% 0,
    completion_tokens = usage$completion_tokens %||% 0,
    prompt_cache_hit_tokens = usage$prompt_cache_hit_tokens %||% 0,
    prompt_cache_miss_tokens = usage$prompt_cache_miss_tokens %||% 0,
    stringsAsFactors = FALSE
  )
})
usage <- do.call(rbind, usage_rows)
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
write_csv_return(usage_summary, "data/derived/formal/deepseek_usage_cost.csv")

runtime <- do.call(rbind, lapply(split(results, results$model_id), function(x) {
  data.frame(
    model_id = x$model_id[1L], n = nrow(x),
    latency_mean_ms = mean(x$latency_ms, na.rm = TRUE),
    latency_median_ms = stats::median(x$latency_ms, na.rm = TRUE),
    latency_total_ms = sum(x$latency_ms, na.rm = TRUE),
    prompt_tokens_total = sum(x$prompt_tokens, na.rm = TRUE),
    completion_tokens_total = sum(x$completion_tokens, na.rm = TRUE),
    total_tokens = sum(x$total_tokens, na.rm = TRUE),
    stringsAsFactors = FALSE
  )
}))
rownames(runtime) <- NULL
write_csv_return(runtime, "data/derived/formal/runtime_summary.csv")

sample_design <- utils::read.csv("data/experiment/formal_sampling_design.csv", stringsAsFactors = FALSE)
json_summary <- summary[summary$representation == "json", , drop = FALSE]
suit_summary <- summary[summary$representation == "suits", , drop = FALSE]
chip_summary <- summary[summary$representation == "chips", , drop = FALSE]
label_state_model_percent <- variance_components$percent[
  variance_components$outcome == "label_agreement" & variance_components$grp == "state_id:model_id"
][1]
mr_state_model_percent <- variance_components$percent[
  variance_components$outcome == "mr_consistent" & variance_components$grp == "state_id:model_id"
][1]
mr_residual_percent <- variance_components$percent[
  variance_components$outcome == "mr_consistent" & variance_components$grp == "Residual"
][1]
lines <- c(
  "# 正式公共实验报告：等价表示下的 LLM 扑克决策可靠性",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 设计",
  "",
  "- 600 个分层状态 × 5 个模型 × 4 种表示 × 2 次重复，共 24,000 次调用。",
  "- 模型：Qwen2.5-0.5B、Qwen2.5-1.5B、Qwen2.5-3B、Gemma-2-2B-it、DeepSeek V4.1 Flash。",
  "- 指标：PokerBench label agreement 与 MR consistency；没有 Solver，不报告 EV loss。",
  "",
  "## 主要发现",
  "",
  sprintf("- JSON 的 label agreement 范围为 %.3f–%.3f，但 MR consistency 仅 %.3f–%.3f；这说明结构化输入会改变决策分布，而不只是改善或恶化平均分。",
          min(json_summary$label_agreement), max(json_summary$label_agreement),
          min(json_summary$mr_consistent, na.rm = TRUE), max(json_summary$mr_consistent, na.rm = TRUE)),
  sprintf("- Suits 的 label agreement 范围为 %.3f–%.3f，MR consistency 为 %.3f–%.3f；平均分稳定并不排除逐状态决策变化。",
          min(suit_summary$label_agreement), max(suit_summary$label_agreement),
          min(suit_summary$mr_consistent, na.rm = TRUE), max(suit_summary$mr_consistent, na.rm = TRUE)),
  sprintf("- Chips 的 label agreement 范围为 %.3f–%.3f，MR consistency 为 %.3f–%.3f；金额呈现方式会影响一部分决策。",
          min(chip_summary$label_agreement), max(chip_summary$label_agreement),
          min(chip_summary$mr_consistent, na.rm = TRUE), max(chip_summary$mr_consistent, na.rm = TRUE)),
  sprintf("- JSON 的最高解析失败率为 %.1f%%；格式失效必须与策略错误分开解释。", 100 * max(json_summary$parse_failure_rate)),
  sprintf("- 对 label agreement，state×model 交互解释约 %.1f%% 的方差；对 MR consistency，state×model 约 %.1f%%，残差约 %.1f%%。",
          label_state_model_percent, mr_state_model_percent, mr_residual_percent),
  "",
  "## 分层抽样",
  "",
  knitr::kable(sample_design, format = "markdown"),
  "",
  "## DeepSeek 实际 API 用量与费用",
  "",
  knitr::kable(usage_summary, format = "markdown", digits = 6),
  "",
  "## 按模型与表示的摘要",
  "",
  knitr::kable(summary, format = "markdown", digits = 3),
  "",
  "## Cluster bootstrap：label agreement",
  "",
  knitr::kable(bootstrap_label, format = "markdown", digits = 3),
  "",
  "## Cluster bootstrap：MR consistency",
  "",
  knitr::kable(bootstrap_mr, format = "markdown", digits = 3),
  "",
  "## 混合模型方差分解",
  "",
  knitr::kable(variance_components, format = "markdown", digits = 3),
  "",
  "- 方差分解使用连续化的 0/1 结果和交叉随机效应，主要用于识别主要变异来源；模型与表示水平的数量较少，应解释为探索性 G-study，而不是稳定的总体方差估计。",
  "",
  "## 分层摘要",
  "",
  knitr::kable(strata, format = "markdown", digits = 3),
  "",
  "## 运行时间",
  "",
  knitr::kable(runtime, format = "markdown", digits = 3),
  "",
  "## 解释边界",
  "",
  "- 这是无 Solver 的正式公共实验，可用于论文的 label-consistency 与 MR-reliability 结果。",
  "- 公共标签仍是优势动作，不是唯一 GTO 动作；模型比较不应表述为真实胜率或 EV 差异。",
  "- DeepSeek 非思考模式的 top_p 固定为 1.0，与本地 top_p=0.95 存在协议差异。",
  "- API Key 不写入 checkpoint、结果或报告。"
)
writeLines(lines, "reports/formal_experiment_report.md", useBytes = TRUE)
cat("reports/formal_experiment_report.md\n")
