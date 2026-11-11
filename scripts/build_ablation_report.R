#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) stop("Usage: <condition> [--calibration] [--models ids] [--n-boot N]", call. = FALSE)
condition <- match.arg(args[1L], prompt_ablation_conditions())
calibration <- "--calibration" %in% args
models <- prompt_ablation_models(condition)
n_boot <- 10000L
if ("--models" %in% args) {
  index <- match("--models", args)
  if (index == length(args)) stop("--models needs a value.", call. = FALSE)
  models <- strsplit(args[index + 1L], ",", fixed = TRUE)[[1L]]
}
if ("--n-boot" %in% args) {
  index <- match("--n-boot", args)
  if (index == length(args)) stop("--n-boot needs a value.", call. = FALSE)
  n_boot <- as.integer(args[index + 1L])
}
mode <- if (calibration) "calibration" else "full"
loaded <- load_prompt_ablation_results(condition, models, require_complete = TRUE, mode = mode)
treatment <- loaded$results
expected_n <- length(models) * if (calibration) 360L else 3600L
if (nrow(treatment) != expected_n) stop("Unexpected treatment result count.", call. = FALSE)

baseline_all <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
baseline <- baseline_all[baseline_all$model_id %in% models &
                         baseline_all$state_id %in% unique(treatment$state_id), , drop = FALSE]
baseline <- ablation_add_metrics(baseline)
treatment <- ablation_add_metrics(treatment)

output_dir <- file.path("data/derived/ablation", condition)
prefix <- if (calibration) "calibration_" else ""
write_csv_return(loaded$audit, file.path(output_dir, paste0(prefix, "audit.csv")))
write_pilot_results(treatment, file.path(output_dir, paste0(prefix, "results.csv")))

baseline_summary <- main_metric_summary(baseline, "model_id")
baseline_summary$condition <- "blind-native"
treatment_summary <- main_metric_summary(treatment, "model_id")
treatment_summary$condition <- condition
summary <- rbind(baseline_summary, treatment_summary)
write_csv_return(summary, file.path(output_dir, paste0(prefix, "summary_by_model.csv")))

transformed <- c("suits", "chips")
primary_metric <- if (condition == "invariance-hint") "mr_all_case" else "parse_failure"
primary_rep <- if (condition == "invariance-hint") transformed else NULL
metrics <- list(
  mr_all_case = transformed,
  parse_failure = NULL,
  label_agreement = NULL,
  mr_consistent = transformed,
  label_agreement_conditional = NULL
)
contrasts <- list()
for (metric in names(metrics)) {
  contrast <- ablation_model_contrasts(baseline, treatment, metric, models,
                                       representation = metrics[[metric]], n_boot = n_boot,
                                       strata_var = "evaluation_at")
  contrasts[[metric]] <- contrast
  write_csv_return(contrast, file.path(output_dir, paste0(prefix, "contrasts_", metric, ".csv")))
}
primary <- contrasts[[primary_metric]]
write_csv_return(primary, file.path(output_dir, paste0(prefix, "primary_contrasts.csv")))

repeat_baseline <- ablation_repeat_summary(baseline)
repeat_baseline$condition <- "blind-native"
repeat_treatment <- ablation_repeat_summary(treatment)
repeat_treatment$condition <- condition
repeat_summary <- rbind(repeat_baseline, repeat_treatment)
write_csv_return(repeat_summary, file.path(output_dir, paste0(prefix, "repeat_summary.csv")))

failure_baseline <- main_failure_summary(main_mr_failure_rows(baseline), "model_id")
failure_baseline$condition <- "blind-native"
failure_treatment <- main_failure_summary(main_mr_failure_rows(treatment), "model_id")
failure_treatment$condition <- condition
failure_summary <- rbind(failure_baseline, failure_treatment)
write_csv_return(failure_summary, file.path(output_dir, paste0(prefix, "failure_decomposition.csv")))

usage <- main_usage_with_deepseek_cost(loaded$details)
write_csv_return(usage, file.path(output_dir, paste0(prefix, "usage_by_model.csv")))

report_path <- if (calibration) {
  paste0("reports/ablation_", condition, "_calibration.md")
} else {
  paste0("reports/ablation_", condition, "_report.md")
}
lines <- c(
  paste0("# ", condition, if (calibration) " 分层校准报告" else " 正式消融报告"),
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 设计与审计",
  "",
  paste0("- 模型数：", length(models), "；每模型请求数：", nrow(treatment) / length(models),
         "；模式：", mode, "。"),
  "- 所有效果量均为 treatment − blind native，按 state × representation × repeat 配对。",
  paste0("- state-cluster bootstrap B=", n_boot, "；每个指标的跨模型检验分别做 Holm 校正。"),
  paste0("- 主要终点：", primary_metric, "；解析失败在 all-case 指标中计为失败。"),
  "",
  knitr::kable(loaded$audit, format = "markdown", digits = 4),
  "",
  "## 主要配对结果",
  "",
  knitr::kable(primary, format = "markdown", digits = 4),
  "",
  "## 条件汇总",
  "",
  knitr::kable(summary, format = "markdown", digits = 4),
  "",
  "## 解析失败率配对差",
  "",
  knitr::kable(contrasts$parse_failure, format = "markdown", digits = 4),
  "",
  "## All-case MR 配对差",
  "",
  knitr::kable(contrasts$mr_all_case, format = "markdown", digits = 4),
  "",
  "## Label agreement 配对差",
  "",
  knitr::kable(contrasts$label_agreement, format = "markdown", digits = 4),
  "",
  "## Conditional MR 配对差",
  "",
  knitr::kable(contrasts$mr_consistent, format = "markdown", digits = 4),
  "",
  "## 重复一致性",
  "",
  knitr::kable(repeat_summary, format = "markdown", digits = 4),
  "",
  "## MR 失败机制分解",
  "",
  knitr::kable(failure_summary, format = "markdown", digits = 4),
  "",
  "## 实际用量",
  "",
  knitr::kable(usage, format = "markdown", digits = 4)
)
writeLines(lines, report_path, useBytes = TRUE)
cat(report_path, "\n")
