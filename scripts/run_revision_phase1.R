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

main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
main$condition <- "blind-native"
ablation <- do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  x <- read.csv(file.path("data/derived/ablation", condition, "results.csv"), stringsAsFactors = FALSE)
  x$condition <- condition
  x
}))
all_results <- bind_main_details(list(main, ablation))

cat("1/10 failure GLM decomposition\n", file = stderr())
glm_all <- revision_failure_glm_all(main)
revision_write(glm_all, "failure_glm_decomposed.csv")
revision_write(glm_all[glm_all$extended, , drop = FALSE], "failure_glm_extended.csv")
main_glm <- glm_all[glm_all$outcome == "mr_failure" & !glm_all$extended &
                    glm_all$cluster_type == "response", , drop = FALSE]
compatible <- data.frame(
  term = main_glm$term, estimate = main_glm$estimate, se = main_glm$se, z = main_glm$z,
  p_value = main_glm$p_value, odds_ratio = main_glm$odds_ratio,
  or_ci_lower = main_glm$or_ci_lower, or_ci_upper = main_glm$or_ci_upper,
  n = main_glm$n, n_states = 600L, n_responses = main_glm$n_clusters,
  singular = FALSE, state_intercept_variance = NA_real_, warnings = "",
  formula = main_glm$formula, stringsAsFactors = FALSE
)
write_csv_return(compatible, "data/derived/main_native/failure_glmm_effects.csv")

cat("2/10 checkpoint metadata and system configuration\n", file = stderr())
details <- revision_checkpoint_details()
stopifnot(nrow(details) == 90000L)
revision_write(revision_system_config(details), "system_config_summary.csv")

cat("3/10 main metric confidence intervals\n", file = stderr())
revision_write(revision_metrics_with_ci(main, n_boot = n_boot), "main_metrics_with_ci.csv")

cat("4/10 valid-pair overlap and intervention quadrants\n", file = stderr())
revision_write(revision_overlap(main, n_boot = n_boot), "mr_repeat_overlap.csv")
revision_write(do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  revision_intervention_quadrants(all_results, condition, n_boot = n_boot)
})), "intervention_valid_quadrants.csv")

cat("5/10 aligned contrasts and street failure profiles\n", file = stderr())
revision_write(revision_family_contrasts(main, n_boot = n_boot), "family_contrasts_aligned.csv")
revision_write(revision_ablation_aligned(all_results, "invariance-hint", n_boot = n_boot),
               "hint_contrasts_aligned.csv")
revision_write(revision_ablation_aligned(all_results, "strict-output", n_boot = n_boot),
               "strict_contrasts_aligned.csv")
revision_write(revision_street_profiles(main, n_boot = n_boot), "street_failure_profiles.csv")
revision_write(revision_street_contrasts(main, n_boot = n_boot), "street_failure_contrasts.csv")

cat("6/10 calibration complement and serving drift\n", file = stderr())
revision_write(do.call(rbind, lapply(prompt_ablation_conditions(), function(condition) {
  revision_calibration_complement(all_results, condition, n_boot = n_boot)
})), "calibration_vs_complement.csv")
revision_write(revision_drift_audit(details, all_results), "serving_drift_audit.csv")
revision_write(revision_deepseek_heterogeneity(all_results), "deepseek_pro_hint_heterogeneity.csv")
revision_write(revision_deepseek_transitions(all_results), "deepseek_pro_action_transitions.csv")

cat("7/10 legal-menu action distributions\n", file = stderr())
revision_write(revision_action_by_legal_config(main), "action_by_legal_config.csv")

cat("8/10 prompt token and text mechanisms\n", file = stderr())
revision_write(revision_prompt_mechanisms(details), "prompt_mechanism_tokens_errors.csv")

cat("9/10 interface serialization reanalysis\n", file = stderr())
canonical <- read.csv("data/derived/formal/combined_results.csv", stringsAsFactors = FALSE)
native <- read.csv("data/derived/formal_native/combined_native_results.csv", stringsAsFactors = FALSE)
revision_write(revision_interface_summary(canonical, native, n_boot = n_boot),
               "interface_serialization_summary.csv")
revision_write(revision_interface_contrasts(canonical, native, n_boot = n_boot),
               "interface_serialization_contrasts.csv")

cat("10/10 complete ablation usage snapshots\n", file = stderr())
for (condition in prompt_ablation_conditions()) {
  loaded <- load_prompt_ablation_results(condition, require_complete = TRUE)
  usage <- main_usage_with_deepseek_cost(loaded$details)
  stopifnot(all(loaded$audit$completed == 3600L), all(usage$n_calls == 3600L))
  write_csv_return(usage, file.path("data/derived/ablation", condition, "full_usage_by_model.csv"))
}

output_files <- c(
  "failure_glm_decomposed.csv", "failure_glm_extended.csv", "system_config_summary.csv",
  "main_metrics_with_ci.csv", "mr_repeat_overlap.csv", "intervention_valid_quadrants.csv",
  "family_contrasts_aligned.csv", "hint_contrasts_aligned.csv", "strict_contrasts_aligned.csv",
  "street_failure_profiles.csv", "street_failure_contrasts.csv", "calibration_vs_complement.csv",
  "serving_drift_audit.csv", "deepseek_pro_hint_heterogeneity.csv",
  "deepseek_pro_action_transitions.csv", "action_by_legal_config.csv",
  "prompt_mechanism_tokens_errors.csv", "interface_serialization_summary.csv",
  "interface_serialization_contrasts.csv"
)
manifest <- data.frame(
  file = output_files,
  rows = vapply(output_files, function(path) nrow(read.csv(file.path("data/derived/revision", path))), integer(1)),
  sha256 = vapply(output_files, function(path) digest::digest(file.path("data/derived/revision", path), algo = "sha256", file = TRUE), character(1)),
  stringsAsFactors = FALSE
)
revision_write(manifest, "manifest.csv")
writeLines(capture.output(sessionInfo()), "data/derived/revision/session_info.txt")

legal <- glm_all[glm_all$term == "legal_action_count" & !glm_all$extended & glm_all$cluster_type == "response", ]
kimi <- read.csv("data/derived/revision/serving_drift_audit.csv")
kimi <- kimi[kimi$model_id == "k3.1-pro", ]
quadrants <- read.csv("data/derived/revision/intervention_valid_quadrants.csv")
sonnet <- quadrants[quadrants$model_id == "claude-sonnet-5.5" & quadrants$condition == "strict-output", ]
interface <- read.csv("data/derived/revision/interface_serialization_contrasts.csv")
qwen_native <- interface[interface$model_id == "qwen25-3b" & interface$comparison == "native-minus-compact" &
                         interface$representation == "chips" & interface$metric == "mr_all_case", ]
report <- c(
  "# 阶段 1：统计修复与现有数据深度重分析",
  "",
  "本阶段未调用任何 LLM API，未修改冻结 checkpoint，未修改论文 TeX。所有重抽样均按街道分层。",
  "",
  "## 核心结果",
  "",
  sprintf("- 修复 GLM 工作权重后，合法动作数 OR = %.3f；response-cluster 95%% CI [%.3f, %.3f]，p = %.3g。",
          legal$odds_ratio, legal$or_ci_lower, legal$or_ci_upper, legal$p_value),
  sprintf("- K3.1 Pro 主实验时间窗为 %s 至 %s。",
          min(kimi$min_utc[kimi$condition == "blind-native"]),
          max(kimi$max_utc[kimi$condition == "blind-native"])),
  paste0("- K3.1 Pro 推理 token 均值（cal / early / late）：",
         paste(sprintf("%.1f", kimi$reasoning_mean[kimi$condition == "blind-native"]), collapse = " / "), "。"),
  sprintf("- Sonnet strict-output 四象限：both valid = %d，rescued = %d，lost = %d，neither = %d。",
          sonnet$n[sonnet$quadrant == "both_valid"], sonnet$n[sonnet$quadrant == "rescued_by_treatment"],
          sonnet$n[sonnet$quadrant == "lost_by_treatment"], sonnet$n[sonnet$quadrant == "neither_valid"]),
  sprintf("- Sonnet 共同有效子集 conditional MR 配对差 = %.4f（95%% CI [%.4f, %.4f]，p = %.3g）。",
          sonnet$conditional_mr[sonnet$quadrant == "both_valid"],
          sonnet$ci_lower[sonnet$quadrant == "both_valid"],
          sonnet$ci_upper[sonnet$quadrant == "both_valid"],
          sonnet$p_value[sonnet$quadrant == "both_valid"]),
  sprintf("- Qwen2.5-3B native-minus-compact 的 all-case MR 差 = %.4f（95%% CI [%.4f, %.4f]）。",
          qwen_native$estimate, qwen_native$ci_lower, qwen_native$ci_upper),
  "",
  "## 输出",
  "",
  "所有新增统计表位于 `data/derived/revision/`；完整文件清单与 SHA-256 见 `manifest.csv`。"
)
writeLines(report, "reports/revision_phase1_report.md", useBytes = TRUE)
cat("Revision phase 1 complete.\n", file = stderr())
