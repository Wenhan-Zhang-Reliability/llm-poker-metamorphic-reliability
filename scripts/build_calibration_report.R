#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

models <- names(hosted_api_models())
paths <- file.path("data/derived/main_native", models, "details.csv")
if (any(!file.exists(paths))) stop("Calibration is incomplete: missing model details.", call. = FALSE)
details <- bind_main_details(lapply(paths, read.csv, stringsAsFactors = FALSE))
usage <- main_usage_summary(details)
if (!setequal(usage$model_id, models) || any(usage$n_calls != 360L)) {
  stop("Calibration is incomplete: expected 360 finalized records per model.", call. = FALSE)
}
if (nrow(main_model_mismatches(details))) stop("Calibration contains model/routing mismatches.", call. = FALSE)
write_csv_return(usage, "data/derived/main_native/usage_by_model.csv")

reliability <- usage[c("model_id", "n_calls", "n_completed", "n_parsed", "n_truncated", "n_empty")]
tokens <- data.frame(
  model_id = usage$model_id,
  calibration_prompt_tokens = usage$prompt_tokens,
  calibration_completion_tokens = usage$completion_tokens,
  calibration_reasoning_tokens = usage$reasoning_tokens,
  projected_full_prompt_millions = usage$projected_full_prompt_tokens / 1e6,
  projected_full_completion_millions = usage$projected_full_completion_tokens / 1e6,
  projected_full_reasoning_millions = usage$projected_full_reasoning_tokens / 1e6,
  calibration_reported_cost = usage$reported_cost,
  projected_full_reported_cost = usage$projected_full_reported_cost,
  stringsAsFactors = FALSE
)
lines <- c(
  "# 主实验 60 状态校准报告",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 设计与用途",
  "",
  "- 60 个分层状态（15 preflop + 45 postflop）× 3 表示 × 2 重复 × 6 hosted 模型，共 2,160 次调用。",
  "- 每模型 360 条；这些结果直接计入正式主实验，后续剩余 540 状态不重复运行。",
  "- hosted 技术上限于 8192 tokens。校准用于成本、额度和输出协议审计，不用于提前发布模型排名。",
  "",
  "## 输出可靠性",
  "",
  knitr::kable(reliability, format = "markdown"),
  "",
  "## 实际用量与全量投影",
  "",
  knitr::kable(tokens, format = "markdown", digits = 4),
  "",
  "全量投影按每模型 3,600 条线性外推，因此剩余 540 状态的用量近似为校准批次的 9 倍；实际值会随状态和推理长度变化。",
  "NA 的 reported cost 表示接口未提供可核实的金额，不能用 tokens 自行虚构价格。",
  "",
  "## 全量前检查",
  "",
  "- 检查 Kimi Console 的剩余 quota / rate-limit 状态和 AMR 成本预算。",
  "- 若截断、空输出、路由不匹配或连续传输错误异常，先修正协议，不直接续跑。",
  "- 校准审核通过前，不启动六模型剩余 19,440 次调用。",
  "- DeepSeek V4 Pro 已单独完成官方模型、协议和价格审核，其全量进度在独立 checkpoint 中记录。"
)
writeLines(lines, "reports/main_calibration_report.md", useBytes = TRUE)
cat("reports/main_calibration_report.md\n")
