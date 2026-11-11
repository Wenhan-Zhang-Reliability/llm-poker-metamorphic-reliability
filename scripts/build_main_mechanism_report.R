#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

results <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
if (nrow(results) != 36000L || !setequal(unique(results$model_id), main_model_ids())) {
  stop("Mechanism analysis requires the final 10-model, 36000-row results.", call. = FALSE)
}
results <- add_main_reliability_metrics(results)
out_dir <- "data/derived/main_native"

pooled_action_input <- results
pooled_action_input$phase <- "all"
pooled_action_input$evaluation_at <- "all"
action_pooled <- main_action_distribution(pooled_action_input)
action_by_street <- main_action_distribution(results)
write_csv_return(action_pooled, file.path(out_dir, "action_distribution.csv"))
write_csv_return(action_by_street, file.path(out_dir, "action_distribution_by_street.csv"))
entropy <- unique(action_pooled[c("model_id", "source", "n_total", "shannon_entropy")])
entropy <- entropy[order(entropy$model_id, entropy$source), , drop = FALSE]
write_csv_return(entropy, file.path(out_dir, "action_entropy.csv"))

mr_rows <- main_mr_failure_rows(results)
mr_model <- main_failure_summary(mr_rows, "model_id")
mr_model_rep <- main_failure_summary(mr_rows, c("model_id", "representation"))
mr_phase <- main_failure_summary(mr_rows, c("model_id", "phase", "evaluation_at"))
mr_features <- main_failure_summary(mr_rows, c("model_id", "phase", "evaluation_at",
                                                "representation", "legal_action_count"))
write_csv_return(mr_model, file.path(out_dir, "failure_decomposition.csv"))
write_csv_return(mr_model_rep, file.path(out_dir, "failure_decomposition_by_representation.csv"))
write_csv_return(mr_phase, file.path(out_dir, "failure_decomposition_by_street.csv"))
write_csv_return(mr_features, file.path(out_dir, "failure_by_state_features.csv"))

repeat_rows <- main_repeat_failure_rows(results)
repeat_model <- main_failure_summary(repeat_rows, "model_id")
repeat_model_rep <- main_failure_summary(repeat_rows, c("model_id", "representation"))
write_csv_return(repeat_model, file.path(out_dir, "repeat_failure_decomposition.csv"))
write_csv_return(repeat_model_rep, file.path(out_dir, "repeat_failure_decomposition_by_representation.csv"))
write_csv_return(main_action_opportunity_rates(results), file.path(out_dir, "action_opportunity_rates.csv"))
write_csv_return(main_original_repeat_rows(results), file.path(out_dir, "original_repeat_baseline.csv"))
write_csv_return(main_mr_repeat_contrasts(results, n_boot = 10000L),
                 file.path(out_dir, "mr_repeat_contrasts.csv"))
write_csv_return(main_mr_repeat_contrasts(results, metric = "delta_conditional", n_boot = 10000L),
                 file.path(out_dir, "mr_repeat_conditional_contrasts.csv"))

feature_groups <- c("model_id", "phase", "evaluation_at", "representation", "legal_action_count")
feature_boot <- cluster_bootstrap_pilot(mr_rows, n_boot = 10000L, metric = "mr_all_case",
                                        group_vars = feature_groups, strata_var = "evaluation_at")
feature_boot$estimate <- 1 - feature_boot$estimate
old_lower <- feature_boot$ci_lower
feature_boot$ci_lower <- 1 - feature_boot$ci_upper
feature_boot$ci_upper <- 1 - old_lower
feature_boot$metric <- "mr_failure"
write_csv_return(feature_boot, file.path(out_dir, "failure_by_state_features_bootstrap.csv"))

glmm_effects <- main_failure_glm(mr_rows)
write_csv_return(glmm_effects, file.path(out_dir, "failure_glmm_effects.csv"))

qwen <- action_pooled[action_pooled$model_id == "qwen25-3b" & action_pooled$source == "model", ]
qwen_dominant <- qwen[which.max(qwen$proportion), ]
qwen_entropy <- entropy$shannon_entropy[entropy$model_id == "qwen25-3b" & entropy$source == "model"]
sonnet <- mr_model[mr_model$model_id == "claude-sonnet-5.5", ]
max_flip <- mr_model[which.max(mr_model$valid_action_flip_rate), ]
max_repeat <- repeat_model[which.max(repeat_model$valid_action_flip_rate), ]

lines <- c(
  "# 十模型主实验机制分析",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 数据与方法",
  "",
  "- 使用最终 36,000 条结果；动作分布只统计 original 条件下的有效模型输出，标签分布使用全部 original 状态。",
  "- MR failure 被互斥分解为 protocol failure 与 valid action flip；两者之和等于 all-case MR failure。",
  "- 同输入重复调用使用相同分解，但它与跨变换 MR failure 是两套平行指标，不相加。",
  "- 状态特征置信区间使用按街道分层的 state-cluster bootstrap，B=10000；共享原始响应用响应簇稳健 logistic 回归处理。", 
  "",
  "## 主要机制发现",
  "",
  sprintf("- Qwen2.5-3B 在 original 有效输出中最常选择 **%s**（%.1f%%），动作 Shannon 熵为 %.3f。",
          qwen_dominant$action_class, 100 * qwen_dominant$proportion, qwen_entropy),
  sprintf("- Sonnet 的变换后 MR failure 为 %.1f%%，其中协议失败占总失败 %.1f%%，有效动作翻转占 %.1f%%。",
          100 * sonnet$failure_rate, 100 * sonnet$protocol_share_of_failures,
          100 * sonnet$valid_flip_share_of_failures),
  sprintf("- 有效跨变换动作翻转率最高的是 **%s**（%.1f%%）。",
          max_flip$model_id, 100 * max_flip$valid_action_flip_rate),
  sprintf("- 有效同输入重复动作翻转率最高的是 **%s**（%.1f%%）。",
          max_repeat$model_id, 100 * max_repeat$valid_action_flip_rate),
  "",
  "## Original 条件动作熵",
  "",
  knitr::kable(entropy, format = "markdown", digits = 3),
  "",
  "## Original 条件动作分布",
  "",
  knitr::kable(action_pooled, format = "markdown", digits = 3),
  "",
  "## 跨变换 MR failure 分解：按模型",
  "",
  knitr::kable(mr_model, format = "markdown", digits = 3),
  "",
  "## 跨变换 MR failure 分解：按模型与表示",
  "",
  knitr::kable(mr_model_rep, format = "markdown", digits = 3),
  "",
  "## 同输入重复 failure 分解：按模型",
  "",
  knitr::kable(repeat_model, format = "markdown", digits = 3),
  "",
  "## 按模型与街道的 MR failure",
  "",
  knitr::kable(mr_phase, format = "markdown", digits = 3),
  "",
  "## MR failure 的原始响应簇稳健 logistic 模型",
  "",
  knitr::kable(glmm_effects[c("term", "odds_ratio", "or_ci_lower", "or_ci_upper",
                              "p_value", "singular", "warnings")], format = "markdown", digits = 4),
  "",
  "完整状态特征表和 bootstrap 置信区间见 `failure_by_state_features.csv` 与 `failure_by_state_features_bootstrap.csv`。"
)
writeLines(lines, "reports/main_mechanism_analysis.md", useBytes = TRUE)
cat("reports/main_mechanism_analysis.md\n")
