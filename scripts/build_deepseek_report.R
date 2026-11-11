.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)
`%||%` <- function(x, y) if (is.null(x)) y else x

local_matrix <- utils::read.csv("data/experiment/pilot_matrix.csv", stringsAsFactors = FALSE)
deepseek_matrix <- utils::read.csv("data/experiment/deepseek_pilot_matrix.csv", stringsAsFactors = FALSE)
local_results <- utils::read.csv("data/derived/pilot/results.csv", stringsAsFactors = FALSE)
deepseek_results <- checkpoint_to_pilot_results("data/derived/deepseek_pilot/checkpoint.jsonl", deepseek_matrix)
write_pilot_results(deepseek_results, "data/derived/deepseek_pilot/results.csv")
combined <- rbind(local_results, deepseek_results)
write_csv_return(combined, "data/derived/deepseek_pilot/combined_results.csv")
summary <- summarize_pilot_results(combined)
write_csv_return(summary, "data/derived/deepseek_pilot/combined_summary.csv")
bootstrap_label <- cluster_bootstrap_pilot(combined, n_boot = 1000, metric = "label_agreement")
bootstrap_mr <- cluster_bootstrap_pilot(combined, n_boot = 1000, metric = "mr_consistent")
write_csv_return(bootstrap_label, "data/derived/deepseek_pilot/combined_bootstrap_label.csv")
write_csv_return(bootstrap_mr, "data/derived/deepseek_pilot/combined_bootstrap_mr.csv")

records <- read_pilot_checkpoint("data/derived/deepseek_pilot/checkpoint.jsonl")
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
    sum(usage$completion_tokens) * 1.20 / 1e6,
  stringsAsFactors = FALSE
)
usage_summary$off_peak_cny_at_7_1 <- usage_summary$off_peak_usd * 7.1
usage_summary$peak_cny_at_7_1 <- usage_summary$peak_usd * 7.1
write_csv_return(usage_summary, "data/derived/deepseek_pilot/usage_cost_summary.csv")

lines <- c(
  "# DeepSeek Flash Pilot 补充报告",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 范围与配置",
  "",
  "- 200 个既有 Pilot 状态 × 4 种表示 × 2 次重复，共 1,600 次 DeepSeek 调用。",
  "- 模型：`deepseek-flash`（DeepSeek-V4.1-Flash-1017）；thinking mode 显式关闭；max_tokens=32。",
  "- 指标仍为 PokerBench label agreement 与 MR consistency，不涉及 Solver EV。",
  "",
  "## 实际 API 用量与费用",
  "",
  knitr::kable(usage_summary, format = "markdown", digits = 6),
  "",
  "- 人民币按 1 USD≈7.1 CNY 粗算；实际扣费以 DeepSeek 账单为准。",
  "",
  "## 与本地模型的合并摘要",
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
  "## 解释边界",
  "",
  "- DeepSeek 结果已与同一 200-state 矩阵上的本地模型直接可比，但仍是 Pilot，不是最终排名。",
  "- API 模型的非思考模式中 top_p 固定为 1.0，与本地 top_p=0.95 存在协议差异，已在结果解释中保留。",
  "- 原始或变换输出解析失败时，相应 MR consistency 记为缺失。",
  "- 本报告不包含 API Key，也不包含 Authorization 信息。"
)
writeLines(lines, "reports/deepseek_pilot_report.md", useBytes = TRUE)
cat("reports/deepseek_pilot_report.md\n")
