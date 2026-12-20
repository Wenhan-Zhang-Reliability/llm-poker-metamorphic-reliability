test_that("conditional MR handles empty valid subsets", {
  out <- revision_interval(numeric(), numeric(), character(), character(), mode = "common")
  expect_true(all(is.na(out)))
  out <- revision_boot_mean(numeric(), character(), character(), n_boot = 5L)
  expect_true(all(is.na(out)))
})

test_that("failure decomposition preserves the expected valid-flip sample size", {
  results <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  rows <- main_mr_failure_rows(results)
  expect_equal(sum(rows$protocol_failure == 0L), 22776L)
  expect_equal(sum(rows$valid_action_flip == 1L), 2883L)
})

test_that("street contrasts use independent state samples", {
  results <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  rows <- main_mr_failure_rows(results)
  a <- rows[rows$evaluation_at == "Preflop", ]
  b <- rows[rows$evaluation_at == "Flop", ]
  out <- revision_unpaired_interval(a$protocol_failure, a$state_id,
                                    b$protocol_failure, b$state_id, n_boot = 5L)
  expect_true(is.finite(out["estimate"]))
  expect_equal(as.numeric(out["estimate"]), mean(a$protocol_failure) - mean(b$protocol_failure),
               tolerance = 1e-12)
})

test_that("strict-output quadrant uses pair validity and conditional differences", {
  main <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  main$condition <- "blind-native"
  strict <- read.csv(file.path(project_root, "data/derived/ablation/strict-output/results.csv"), stringsAsFactors = FALSE)
  strict$condition <- "strict-output"
  all_results <- bind_main_details(list(main, strict))
  out <- revision_intervention_quadrants(all_results, "strict-output", n_boot = 5L)
  sonnet <- out[out$model_id == "claude-sonnet-5.5", ]
  expect_equal(sum(sonnet$n), 2400L)
  expect_equal(sonnet$n[sonnet$quadrant == "both_valid"], 1482L)
  expect_equal(sonnet$n[sonnet$quadrant == "rescued_by_treatment"], 751L)
  expect_equal(sonnet$n[sonnet$quadrant == "lost_by_treatment"], 45L)
  expect_equal(sonnet$n[sonnet$quadrant == "neither_valid"], 122L)
  expect_true(is.finite(sonnet$conditional_mr[sonnet$quadrant == "both_valid"]))
})

test_that("interface reanalysis keeps original MR undefined and chips contrasts finite", {
  canonical <- read.csv(file.path(project_root, "data/derived/formal/combined_results.csv"), stringsAsFactors = FALSE)
  native <- read.csv(file.path(project_root, "data/derived/formal_native/combined_native_results.csv"), stringsAsFactors = FALSE)
  summary <- revision_interface_summary_one(canonical, "canonical-compact", "qwen25-3b", "original", n_boot = 5L)
  expect_true(all(is.na(summary$estimate[summary$metric != "label_agreement"])))
  out <- revision_interface_contrasts(canonical, native, n_boot = 5L)
  qwen <- out[out$model_id == "qwen25-3b" & out$comparison == "native-minus-compact" &
              out$representation == "chips" & out$metric == "mr_all_case", ]
  expect_equal(nrow(qwen), 1L)
  expect_true(is.finite(qwen$estimate))
})


test_that("original repeat valid counts use unique states", {
  results <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  out <- revision_overlap(results, n_boot = 5L)
  qwen <- out[out$model_id == "qwen25-3b", ]
  expect_equal(qwen$n_original_repeat_valid, 589L)
  expect_equal(qwen$n_mr_valid, 2354L)
})


test_that("drift audit keeps calibration and complement subsets distinct", {
  setwd(project_root)
  main <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  main$condition <- "blind-native"
  details <- revision_checkpoint_details()
  out <- revision_drift_audit(details, main)
  cal <- out[out$subset == "cal_60", ]
  noncal <- out[out$subset == "noncal_540", ]
  expect_true(all(cal$n == 360L))
  expect_true(all(cal$n_states == 60L))
  expect_true(all(noncal$n == 3240L))
  expect_true(all(noncal$n_states == 540L))
  kimi <- out[out$model_id == "k3.1-pro" & out$condition == "blind-native" & out$subset == "cal_60", ]
  expect_equal(kimi$reasoning_mean, 1112.663888888889, tolerance = 1e-8)
  expect_equal(kimi$reasoning_median, 562)
})

test_that("conditional contrasts exclude original and use valid pair counts", {
  main <- read.csv(file.path(project_root, "data/derived/main_native/combined_results.csv"), stringsAsFactors = FALSE)
  main$condition <- "blind-native"
  strict <- read.csv(file.path(project_root, "data/derived/ablation/strict-output/results.csv"), stringsAsFactors = FALSE)
  strict$condition <- "strict-output"
  all_results <- bind_main_details(list(main, strict))
  aligned <- revision_ablation_aligned(all_results, "strict-output", n_boot = 5L)
  conditional <- aligned[aligned$metric == "mr_consistent", ]
  expect_true(all(conditional$n_pairs <= 2400L))
  sonnet <- conditional[conditional$model_id == "claude-sonnet-5.5" & conditional$mode == "common", ]
  expect_equal(sonnet$estimate, -0.004723347, tolerance = 1e-8)
  family <- revision_family_contrasts(main, n_boot = 5L)
  haiku <- family[family$model_a == "claude-haiku-5.5" & family$model_b == "claude-sonnet-5.5" &
                  family$metric == "mr_consistent" & family$mode == "marginal", ]
  expect_equal(haiku$estimate, -0.10951628, tolerance = 1e-8)
  expect_true(all(family$n_pairs[family$metric == "mr_consistent" & family$mode == "common"] <= 2400L))
  expect_true(all(haiku$sidak_lower <= haiku$ci_lower & haiku$sidak_upper >= haiku$ci_upper))
})

test_that("interface comparisons use representation-aware pairing and directions", {
  canonical <- read.csv(file.path(project_root, "data/derived/formal/combined_results.csv"), stringsAsFactors = FALSE)
  native <- read.csv(file.path(project_root, "data/derived/formal_native/combined_native_results.csv"), stringsAsFactors = FALSE)
  out <- revision_interface_contrasts(canonical, native, n_boot = 5L)
  deepseek <- out[out$model_id == "deepseek-flash" & out$comparison == "json-minus-original" &
                  out$metric == "label_agreement", ]
  expect_equal(deepseek$estimate, 0.0433333333333333, tolerance = 1e-8)
  qwen <- out[out$model_id == "qwen25-0.5b" & out$comparison == "json-minus-original" &
              out$metric == "label_agreement", ]
  expect_equal(qwen$estimate, -0.291666666666667, tolerance = 1e-8)
  original <- out[out$comparison == "native-minus-compact" & out$representation == "original" &
                  out$metric == "mr_consistent", ]
  expect_true(all(is.na(original$estimate)))
  pooled <- out[out$comparison == "native-minus-compact" & out$representation == "pooled_mr" &
                out$metric == "mr_all_case", ]
  expect_true(all(is.finite(pooled$estimate)))
  json_chips <- out[out$comparison == "json-minus-chips" & out$metric == "mr_all_case", ]
  expect_true(all(is.finite(json_chips$estimate)))
})


test_that("json cross-representation failure contrasts use the other representation", {
  canonical <- read.csv(file.path(project_root, "data/derived/formal/combined_results.csv"), stringsAsFactors = FALSE)
  native <- read.csv(file.path(project_root, "data/derived/formal_native/combined_native_results.csv"), stringsAsFactors = FALSE)
  out <- revision_interface_contrasts(canonical, native, n_boot = 5L)
  suits <- out[out$model_id == "qwen25-0.5b" & out$comparison == "json-minus-suits" &
               out$metric == "protocol_failure", ]
  expect_equal(suits$estimate, 0.568333333333333, tolerance = 1e-8)
  chips <- out[out$model_id == "qwen25-0.5b" & out$comparison == "json-minus-chips" &
               out$metric == "protocol_failure", ]
  expect_equal(chips$estimate, 0.541666666666667, tolerance = 1e-8)
})
