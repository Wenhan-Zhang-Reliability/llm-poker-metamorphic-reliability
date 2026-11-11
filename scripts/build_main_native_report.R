#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
n_boot <- 10000L
if (length(args)) {
  if (length(args) != 2L || args[1L] != "--n-boot") stop("Usage: [--n-boot N]", call. = FALSE)
  n_boot <- as.integer(args[2L])
}
if (is.na(n_boot) || n_boot < 1L) stop("n_boot must be positive.", call. = FALSE)

bootstrap_stratified <- function(...) cluster_bootstrap_pilot(..., strata_var = "evaluation_at")

loaded <- load_main_results()
results <- loaded$results
if (!setequal(unique(results$model_id), main_model_ids()) || nrow(results) != 36000L) {
  stop("Final report requires 10 models and 36000 results.", call. = FALSE)
}
write_csv_return(loaded$audit, "data/derived/main_native/request_audit.csv")
write_pilot_results(results, "data/derived/main_native/combined_results.csv")

pooled <- main_metric_summary(results, group_vars = "model_id")
by_representation <- main_metric_summary(results, group_vars = c("model_id", "representation"))
write_csv_return(pooled, "data/derived/main_native/summary_by_model.csv")
write_csv_return(by_representation, "data/derived/main_native/summary_by_model_representation.csv")

repeats <- main_repeat_agreement(results)
write_csv_return(repeats, "data/derived/main_native/repeat_pairs.csv")
repeat_summary <- do.call(rbind, lapply(split(repeats, interaction(repeats$model_id, repeats$representation,
                                                                  drop = TRUE)), function(x) {
  data.frame(model_id = x$model_id[1L], representation = x$representation[1L], n_pairs = nrow(x),
             repeat_all_case = mean(x$repeat_all_case),
             repeat_conditional = mean(x$repeat_conditional, na.rm = TRUE), stringsAsFactors = FALSE)
}))
rownames(repeat_summary) <- NULL
write_csv_return(repeat_summary, "data/derived/main_native/repeat_summary.csv")

bootstrap_label <- bootstrap_stratified(results, n_boot = n_boot, metric = "label_agreement",
                                           group_vars = c("model_id", "representation"))
transformed <- results[results$representation != "original", , drop = FALSE]
bootstrap_mr_all <- bootstrap_stratified(transformed, n_boot = n_boot, metric = "mr_all_case",
                                            group_vars = "model_id")
bootstrap_mr_all_rep <- bootstrap_stratified(transformed, n_boot = n_boot, metric = "mr_all_case",
                                                group_vars = c("model_id", "representation"))
bootstrap_mr_conditional <- bootstrap_stratified(transformed, n_boot = n_boot, metric = "mr_consistent",
                                                    group_vars = c("model_id", "representation"))
bootstrap_repeat <- bootstrap_stratified(repeats, n_boot = n_boot, metric = "repeat_all_case",
                                            group_vars = c("model_id", "representation"))
write_csv_return(bootstrap_label, "data/derived/main_native/bootstrap_label.csv")
write_csv_return(bootstrap_mr_all, "data/derived/main_native/bootstrap_mr_all_case.csv")
write_csv_return(bootstrap_mr_all_rep, "data/derived/main_native/bootstrap_mr_all_case_by_representation.csv")
write_csv_return(bootstrap_mr_conditional, "data/derived/main_native/bootstrap_mr_conditional.csv")
write_csv_return(bootstrap_repeat, "data/derived/main_native/bootstrap_repeat.csv")

contrasts <- main_family_contrasts(results, metric = "mr_all_case", n_boot = n_boot,
                                  strata_var = "evaluation_at")
if (nrow(contrasts) != 4L) stop("Expected four prespecified family contrasts.", call. = FALSE)
write_csv_return(contrasts, "data/derived/main_native/paired_family_contrasts.csv")

variance <- rbind(
  fit_variance_decomposition(results, "label_agreement"),
  fit_variance_decomposition(results, "mr_all_case"),
  fit_variance_decomposition(results, "mr_consistent")
)
write_csv_return(variance, "data/derived/main_native/variance_components.csv")

details <- collect_main_details()
usage <- main_usage_with_deepseek_cost(details)
write_csv_return(usage, "data/derived/main_native/usage_by_model.csv")

report_pooled <- pooled[c("model_id", "n", "label_agreement", "label_agreement_conditional",
                          "parse_failure_rate", "mr_all_case", "mr_conditional")]
report_usage <- usage[c("model_id", "n_calls", "n_parsed", "n_truncated", "n_empty",
                        "prompt_tokens", "completion_tokens", "reasoning_tokens", "cached_tokens",
                        "reported_cost", "off_peak_usd", "peak_usd")]
lines <- c(
  "# 10 模型 PokerBench-native 主实验报告",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 设计",
  "",
  "- 600 个固定分层状态 × 10 模型 × original/suits/chips × 2 重复，共 36,000 次调用。",
  "- 主要终点为变换后 all-case MR consistency；无效输出和缺失按 failure 计入。conditional MR 仅作敏感性分析。",
  "- Label agreement 是 PokerBench dominant-action 标签一致性，不是 GTO 正确率或 EV。",
  "- Prompt 为 PokerBench-style zero-shot native，不声称复现原论文 five-shot。",
  paste0("- 置信区间使用 state-cluster bootstrap，B = ", n_boot, "；同家族配对比较使用 Holm 校正。"),
  "",
  "## Request、路由与生成参数审计",
  "",
  knitr::kable(loaded$audit, format = "markdown"),
  "",
  "## 按模型的主要结果",
  "",
  knitr::kable(report_pooled, format = "markdown", digits = 3),
  "",
  "## 按模型与表示的结果",
  "",
  knitr::kable(by_representation, format = "markdown", digits = 3),
  "",
  "## Pooled all-case MR cluster bootstrap",
  "",
  knitr::kable(bootstrap_mr_all, format = "markdown", digits = 3),
  "",
  "## All-case MR：按表示的 cluster bootstrap",
  "",
  knitr::kable(bootstrap_mr_all_rep, format = "markdown", digits = 3),
  "",
  "## 同家族配对差异（model_a - model_b）",
  "",
  knitr::kable(contrasts, format = "markdown", digits = 3),
  "",
  "## 重复一致性",
  "",
  knitr::kable(repeat_summary, format = "markdown", digits = 3),
  "",
  "## 方差分解",
  "",
  knitr::kable(variance, format = "markdown", digits = 3),
  "",
  "## 实际用量与费用",
  "",
  knitr::kable(report_usage, format = "markdown", digits = 4),
  "",
  "DeepSeek 费用按官方价格与实际缓存/输出 tokens 估算；AMR reported cost 仅采用响应中提供的金额。NA 不作价格猜测。",
  "",
  "## 解释边界",
  "",
  "- 不同 hosted 服务使用各自已验证的生成协议；跨模型差异不应解释为纯粹的架构效应。",
  "- GPT/Claude 结果来自 Open Design AMR 路由，Kimi 与 DeepSeek 来自各自官方 API。",
  "- 8192 tokens 是 hosted 技术上限；截断和空输出单独报告。",
  "- 本报告不包含 Solver EV，也不将标签一致性称为真实扑克盈利能力。"
)
writeLines(lines, "reports/main_native_experiment_report.md", useBytes = TRUE)
cat("reports/main_native_experiment_report.md\n")
