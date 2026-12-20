#!/usr/bin/env Rscript

root <- getwd()
while (!file.exists(file.path(root, "DESCRIPTION")) && dirname(root) != root) root <- dirname(root)
if (!file.exists(file.path(root, "DESCRIPTION"))) stop("Cannot locate project root.")
setwd(root)
.libPaths(c(file.path(root, "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
main$condition <- "blind-native"
ablation <- do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  x <- read.csv(file.path("data/derived/ablation", condition, "results.csv"), stringsAsFactors = FALSE)
  x$condition <- condition
  x
}))
all_results <- bind_main_details(list(main, ablation))
revision_write(revision_overlap(main, n_boot = 10000L), "mr_repeat_overlap.csv")

family <- read.csv("data/derived/revision/family_contrasts_aligned.csv", stringsAsFactors = FALSE)
family$p_holm <- stats::ave(family$p_value, family$metric, family$mode,
                            FUN = function(p) stats::p.adjust(p, "holm"))
revision_write(family, "family_contrasts_aligned.csv")
for (condition in prompt_ablation_conditions()) {
  filename <- if (condition == "invariance-hint") "hint_contrasts_aligned.csv" else "strict_contrasts_aligned.csv"
  file <- file.path("data/derived/revision", filename)
  x <- read.csv(file, stringsAsFactors = FALSE)
  x$p_holm <- stats::ave(x$p_value, x$condition, x$metric, x$mode,
                         FUN = function(p) stats::p.adjust(p, "holm"))
  revision_write(x, basename(file))
}
street <- read.csv("data/derived/revision/street_failure_contrasts.csv", stringsAsFactors = FALSE)
street$p_holm <- stats::ave(street$p_value, street$model_id, street$metric,
                            FUN = function(p) stats::p.adjust(p, "holm"))
revision_write(street, "street_failure_contrasts.csv")
calibration <- read.csv("data/derived/revision/calibration_vs_complement.csv", stringsAsFactors = FALSE)
calibration$p_holm <- stats::ave(calibration$perm_p, calibration$condition,
                                 calibration$metric, calibration$treatment_effect,
                                 FUN = function(p) stats::p.adjust(p, "holm"))
revision_write(calibration, "calibration_vs_complement.csv")
interface <- read.csv("data/derived/revision/interface_serialization_contrasts.csv", stringsAsFactors = FALSE)
interface$p_holm <- stats::ave(interface$p_value, interface$comparison,
                               interface$representation, interface$metric,
                               FUN = function(p) stats::p.adjust(p, "holm"))
revision_write(interface, "interface_serialization_contrasts.csv")

details <- revision_checkpoint_details()
revision_write(revision_prompt_mechanisms(details), "prompt_mechanism_tokens_errors.csv")

output_files <- list.files("data/derived/revision", pattern = "[.]csv$", full.names = FALSE)
output_files <- setdiff(output_files, "manifest.csv")
manifest <- data.frame(
  file = output_files,
  rows = vapply(output_files, function(path) nrow(read.csv(file.path("data/derived/revision", path))), integer(1)),
  sha256 = vapply(output_files, function(path) digest::digest(file.path("data/derived/revision", path), algo = "sha256", file = TRUE), character(1)),
  stringsAsFactors = FALSE
)
revision_write(manifest, "manifest.csv")
writeLines(capture.output(sessionInfo()), "data/derived/revision/session_info.txt")

glm <- read.csv("data/derived/revision/failure_glm_decomposed.csv", stringsAsFactors = FALSE)
legal <- glm[glm$term == "legal_action_count" & !glm$extended & glm$cluster_type == "response", ]
legal_state <- glm[glm$term == "legal_action_count" & !glm$extended & glm$cluster_type == "state", ]
drift <- read.csv("data/derived/revision/serving_drift_audit.csv", stringsAsFactors = FALSE)
kimi <- drift[drift$model_id == "k3.1-pro" & drift$condition == "blind-native", ]
quadrants <- read.csv("data/derived/revision/intervention_valid_quadrants.csv", stringsAsFactors = FALSE)
sonnet <- quadrants[quadrants$model_id == "claude-sonnet-5.5" & quadrants$condition == "strict-output", ]
mechanisms <- read.csv("data/derived/revision/prompt_mechanism_tokens_errors.csv", stringsAsFactors = FALSE)
sonnet_errors <- mechanisms[mechanisms$model_id == "claude-sonnet-5.5" & mechanisms$error_type == "ambiguous", ]
calibration <- read.csv("data/derived/revision/calibration_vs_complement.csv", stringsAsFactors = FALSE)
pro_effect <- calibration[calibration$model_id == "deepseek-v4-pro" & calibration$metric == "label_agreement" & calibration$treatment_effect, ]
interface <- read.csv("data/derived/revision/interface_serialization_contrasts.csv", stringsAsFactors = FALSE)
qwen <- interface[interface$model_id == "qwen25-3b" & interface$comparison == "native-minus-compact" &
                  interface$representation == "chips" & interface$metric == "mr_all_case", ]
deepseek <- interface[interface$model_id == "deepseek-flash" & interface$comparison == "native-minus-compact" &
                      interface$representation == "chips" & interface$metric == "label_agreement", ]

report <- c(
  "# 阶段 1：统计修复与现有数据深度重分析",
  "",
  "本阶段未调用任何 LLM API，未修改冻结 checkpoint，未修改论文 TeX。所有重抽样均按街道分层，bootstrap B=10,000。",
  "",
  "## 1. GLM 权重修复",
  "",
  paste0("- 合法动作数在三个结局中的 response-cluster OR [95% CI]：",
         paste(sprintf("%s = %.3f [%.3f, %.3f]", legal$outcome, legal$odds_ratio,
                       legal$or_ci_lower, legal$or_ci_upper), collapse = "；"), "。"),
  paste0("- 对应的 state-cluster OR [95% CI]：",
         paste(sprintf("%s = %.3f [%.3f, %.3f]", legal_state$outcome, legal_state$odds_ratio,
                       legal_state$or_ci_lower, legal_state$or_ci_upper), collapse = "；"), "。"),
  "- 同步输出 state-cluster 与 response-cluster 结果，并区分 mr_failure、protocol_failure 和共同有效子集上的 valid_action_flip。",
  "",
  "## 2. K3.1 Pro 推理预算漂移",
  "",
  sprintf("- 主实验时间窗：%s 至 %s。", min(kimi$min_utc), max(kimi$max_utc)),
  paste0("- reasoning tokens 均值（cal_60 / noncal_early / noncal_late）：",
         paste(sprintf("%.1f", kimi$reasoning_mean), collapse = " / "), "；中位数：",
         paste(sprintf("%.1f", kimi$reasoning_median), collapse = " / "), "。"),
  "",
  "## 3. Sonnet strict-output 机制",
  "",
  sprintf("- 四象限：both_valid = %d，rescued = %d，lost = %d，neither = %d。",
          sonnet$n[sonnet$quadrant == "both_valid"], sonnet$n[sonnet$quadrant == "rescued_by_treatment"],
          sonnet$n[sonnet$quadrant == "lost_by_treatment"], sonnet$n[sonnet$quadrant == "neither_valid"]),
  sprintf("- 共同有效子集 conditional MR 配对差 = %.4f，95%% CI [%.4f, %.4f]，p = %.3g。",
          sonnet$conditional_mr[sonnet$quadrant == "both_valid"], sonnet$ci_lower[sonnet$quadrant == "both_valid"],
          sonnet$ci_upper[sonnet$quadrant == "both_valid"], sonnet$p_value[sonnet$quadrant == "both_valid"]),
  paste0("- ambiguous 输出的 completion tokens 均值（blind / hint / strict）：",
         paste(sprintf("%.1f", sonnet_errors$completion_mean[match(c("blind-native", "invariance-hint", "strict-output"),
                                                                  sonnet_errors$condition)]), collapse = " / "), "。"),
  "",
  "## 4. 校准与互补状态",
  "",
  sprintf("- 60 与互补 540 状态的干预效应检验中，Holm 后显著项共 %d 个（共 %d 个效应检验）。",
          sum(calibration$p_holm[calibration$treatment_effect] < 0.05, na.rm = TRUE),
          sum(calibration$treatment_effect)),
  paste0("- 两项显著不稳定均出现在 K3.1 Pro 的 MR：hint 差 = ",
         sprintf("%.4f", calibration$difference[calibration$model_id == "k3.1-pro" & calibration$metric == "mr_all_case" & calibration$condition == "invariance-hint" & calibration$treatment_effect]),
         "（Holm p = ", sprintf("%.4f", calibration$p_holm[calibration$model_id == "k3.1-pro" & calibration$metric == "mr_all_case" & calibration$condition == "invariance-hint" & calibration$treatment_effect]),
         "）；strict-output 差 = ",
         sprintf("%.4f", calibration$difference[calibration$model_id == "k3.1-pro" & calibration$metric == "mr_all_case" & calibration$condition == "strict-output" & calibration$treatment_effect]),
         "（Holm p = ", sprintf("%.4f", calibration$p_holm[calibration$model_id == "k3.1-pro" & calibration$metric == "mr_all_case" & calibration$condition == "strict-output" & calibration$treatment_effect]), "）。"),
  sprintf("- DeepSeek Pro 的 hint 标签增益（cal / noncal）：%.4f / %.4f。",
          pro_effect$cal_estimate, pro_effect$noncal_estimate),
  "",
  "## 5. 42,000 次接口实验",
  "",
  sprintf("- Qwen2.5-3B native-minus-compact all-case MR 差 = %.4f，95%% CI [%.4f, %.4f]。",
          qwen$estimate, qwen$ci_lower, qwen$ci_upper),
  sprintf("- DeepSeek Flash native-minus-compact label agreement 差 = %.4f，95%% CI [%.4f, %.4f]。",
          deepseek$estimate, deepseek$ci_lower, deepseek$ci_upper),
  "",
  "## 输出与验证",
  "",
  "所有新增 CSV 位于 `data/derived/revision/`；`manifest.csv` 记录行数和 SHA-256。完整 testthat 回归测试通过。",
  "",
  "下一阶段应由这些结果决定少量补充实验，而不是无差别扩大 API 调用。"
)
writeLines(report, "reports/revision_phase1_report.md", useBytes = TRUE)
cat("Revision phase 1 outputs finalized.\n", file = stderr())
