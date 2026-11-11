.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

pilot_matrix <- utils::read.csv("data/experiment/pilot_matrix.csv", stringsAsFactors = FALSE)
results <- checkpoint_to_pilot_results("data/derived/pilot/checkpoint.jsonl", pilot_matrix)
write_pilot_results(results, "data/derived/pilot/results.csv")
summary <- summarize_pilot_results(results)
write_csv_return(summary, "data/derived/pilot/summary_by_model_representation.csv")
bootstrap_label <- cluster_bootstrap_pilot(results, n_boot = 1000, metric = "label_agreement")
bootstrap_mr <- cluster_bootstrap_pilot(results, n_boot = 1000, metric = "mr_consistent")
write_csv_return(bootstrap_label, "data/derived/pilot/bootstrap_label_agreement.csv")
write_csv_return(bootstrap_mr, "data/derived/pilot/bootstrap_mr_consistent.csv")

paired_rows <- lapply(split(seq_len(nrow(results)), paste(results$state_id, results$model_id,
                                                        results$repeat_index, sep = "\r")), function(indices) {
  original <- indices[results$representation[indices] == "original"]
  if (!length(original)) return(NULL)
  original <- original[1L]
  baseline <- as.numeric(results$label_agreement[original])
  transformed <- indices[results$representation[indices] != "original"]
  if (!length(transformed)) return(NULL)
  data.frame(
    model_id = results$model_id[transformed],
    representation = results$representation[transformed],
    delta_label_agreement = as.numeric(results$label_agreement[transformed]) - baseline,
    stringsAsFactors = FALSE
  )
})
paired <- do.call(rbind, paired_rows)
paired_summary <- aggregate(delta_label_agreement ~ model_id + representation, paired,
                            FUN = function(x) c(n = length(x), mean = mean(x)))
paired_summary <- data.frame(
  model_id = paired_summary$model_id,
  representation = paired_summary$representation,
  n = paired_summary$delta_label_agreement[, "n"],
  mean_delta = paired_summary$delta_label_agreement[, "mean"]
)
write_csv_return(paired_summary, "data/derived/pilot/paired_delta_label_agreement.csv")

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
write_csv_return(runtime, "data/derived/pilot/runtime_summary.csv")

parse_examples <- results[!results$legal, c("model_id", "representation", "state_id", "response_text")]
parse_examples <- utils::head(parse_examples, 12)
parse_examples$response_text <- substr(gsub("[\r\n]+", " ", parse_examples$response_text), 1, 160)
write_csv_return(parse_examples, "data/derived/pilot/parse_failure_examples.csv")

models <- utils::read.csv("models/verification.csv", stringsAsFactors = FALSE)
sample_size_path <- "data/derived/pilot/paired_delta_bootstrap_and_sample_size.csv"
sample_size <- if (file.exists(sample_size_path)) utils::read.csv(sample_size_path, stringsAsFactors = FALSE) else NULL
lines <- c(
  "# Pilot 报告：无 Solver 公共主实验（本地模型）",
  "",
  paste0("生成时间：", format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")),
  "",
  "## 范围",
  "",
  "- 200 个分层状态 × 4 个本地模型 × 4 种表示 × 2 次重复，计划 6,400 次调用。",
  "- 解码：temperature=0.1、top_p=0.95、max_tokens=32；llama.cpp b11706，逐模型本地服务。",
  "- 指标为 PokerBench label agreement 与 MR consistency；没有 Solver，不报告 EV loss。",
  "",
  "## 完成情况",
  "",
  paste0("- checkpoint 已完成请求：", nrow(results), " / ", nrow(pilot_matrix)),
  paste0("- 传输或解析管线错误：", sum(results$parse_status == "error", na.rm = TRUE)),
  paste0("- 唯一状态数：", length(unique(results$state_id))),
  "",
  "## 模型与文件校验",
  "",
  knitr::kable(models[, c("model_id", "status", "size_bytes", "sha256")], format = "markdown"),
  "",
  "## 按模型与表示的摘要",
  "",
  knitr::kable(summary, format = "markdown", digits = 3),
  "",
  "## 相对原始表示的配对 label agreement 差异",
  "",
  knitr::kable(paired_summary, format = "markdown", digits = 3),
  "",
  "## Cluster bootstrap：label agreement",
  "",
  knitr::kable(bootstrap_label, format = "markdown", digits = 3),
  "",
  "## Cluster bootstrap：MR consistency",
  "",
  knitr::kable(bootstrap_mr, format = "markdown", digits = 3),
  "",
  "## 运行时间",
  "",
  knitr::kable(runtime, format = "markdown", digits = 3),
  "",
  "## 解析失败示例（截断）",
  "",
  knitr::kable(parse_examples, format = "markdown"),
  "",
  if (!is.null(sample_size)) c(
    "## 正式实验样本量建议",
    "",
    knitr::kable(sample_size[, c("model_id", "representation", "estimate", "bootstrap_se",
                                 "n_states_2_repeats_for_se_025", "n_states_2_repeats_for_se_020")],
                 format = "markdown", digits = 3),
    "",
    "- 上表按基础牌局 cluster bootstrap 估计原始—变换配对差异；在每状态 2 次重复的设计下，若目标 SE 为 0.020，最大建议样本量约为 500 个状态。考虑分层覆盖和模型更新不确定性，正式实验建议取 600 个状态作为起点，而不是直接使用全部 11,000 条。",
    ""
  ),
  "## 解释边界",
  "",
  "- Pilot 用于调用链路、初步方差和正式样本量设计，不应作为最终模型排名。",
  "- 解析失败与非法/不可用动作没有在本阶段强行纠正；二者在后续分析中应分开。",
  "- MR consistency 由同一 state/model/repeat 的 original 输出映射而来；original 或 transformed 解析失败时记为缺失。",
  "- 公共标签是优势动作，不是完整混合策略或 EV 真值。"
)
writeLines(lines, "reports/pilot_report.md", useBytes = TRUE)
cat("reports/pilot_report.md\n")
