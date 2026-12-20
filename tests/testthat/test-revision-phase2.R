test_that("strict-output extension isolates calibration and full matrices", {
  setwd(project_root)
  models <- revision_strict_new_models()
  calibration <- revision_strict_matrix(models, "calibration")
  expect_equal(nrow(calibration), 1800L)
  expect_equal(length(unique(calibration$state_id)), 60L)
  expect_equal(anyDuplicated(calibration$request_id), 0L)
  full <- revision_strict_matrix(models, "full")
  expect_equal(nrow(full), 18000L)
  expect_equal(anyDuplicated(full$request_id), 0L)
})

test_that("sensitivity design balances sixteen strata and preserves transformations", {
  setwd(project_root)
  sampled <- revision_sensitivity_design(seed = 20261220L)
  expect_equal(length(sampled$states), 120L)
  expect_equal(nrow(sampled$design), 16L)
  expect_true(all(sampled$design$target %in% 7:8))
  expect_equal(sum(sampled$design$target), 120L)
  audit <- revision_sensitivity_transform_audit(sampled$states)
  expect_true(all(audit$oracle_pass))
  expect_true(all(audit$round_trip_pass))
})

test_that("sensitivity matrix is interleaved and isolated", {
  setwd(project_root)
  sampled <- revision_sensitivity_design(seed = 20261220L)
  matrix <- revision_sensitivity_matrix(sampled$states, c("qwen25-3b", "gemma2-2b"))
  expect_equal(nrow(matrix), 2880L)
  expect_equal(anyDuplicated(matrix$request_id), 0L)
  expect_equal(length(unique(matrix$state_id)), 120L)
  expect_equal(sum(matrix$representation == "chips_half"), 480L)
  expect_equal(sum(matrix$representation == "chips_ten"), 480L)
  expect_equal(sum(matrix$representation == "action_order_rev"), 480L)
})

test_that("JSON failure contrasts use the other representation", {
  canonical <- read.csv(file.path(project_root, "data/derived/formal/combined_results.csv"), stringsAsFactors = FALSE)
  native <- read.csv(file.path(project_root, "data/derived/formal_native/combined_native_results.csv"), stringsAsFactors = FALSE)
  out <- revision_interface_contrasts(canonical, native, n_boot = 5L)
  suits <- out[out$model_id == "qwen25-0.5b" & out$comparison == "json-minus-suits" &
               out$metric == "protocol_failure", ]
  expect_equal(suits$estimate, 0.568333333333333, tolerance = 1e-8)
})

test_that("phase2 gate uses OpenDesign Go rates and cached tokens", {
  usage <- read.csv(file.path(project_root, "data/derived/revision/phase2_calibration_usage.csv"),
                    stringsAsFactors = FALSE)
  gate <- revision_phase2_cost_gate(usage)
  sol <- gate[gate$model_id == "gpt-6-sol", ]
  expect_equal(sol$projected_cost_usd, 1.526187, tolerance = 1e-8)
  expect_equal(unique(gate$projected_total_cost_usd), 2.752886022, tolerance = 1e-8)
  expect_true(all(gate$gate_pass))
  expect_true(all(gate$projected_total_cost_usd < 8))
})

test_that("sensitivity contrasts pair different representations by state and repeat", {
  representations <- c("original", "suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  results <- expand.grid(state_id = c("s1", "s2"), representation = representations,
                         repeat_index = 1:2, stringsAsFactors = FALSE)
  results$model_id <- "toy"
  results$phase <- "Preflop"
  results$evaluation_at <- "Preflop"
  results$parse_status <- "ok"
  results$parsed_action <- "call"
  results$available_moves <- "fold | call"
  results$label_agreement <- results$representation != "suits_swap"
  results$mr_consistent <- ifelse(results$representation == "original", NA_real_, 1)
  results$mr_consistent[results$state_id == "s1" & results$representation == "suits_cycle3" &
                          results$repeat_index == 1L] <- 0
  out <- revision_sensitivity_contrasts(results, n_boot = 10L)
  expect_equal(nrow(out), 48L)
  expect_true(all(is.finite(out$estimate)))
  direct <- out[out$comparison == "suits_swap-original" & out$metric == "label_agreement", ]
  expect_equal(direct$estimate, -1)
  protocol <- out[out$comparison == "suits_swap-original-repeat" & out$metric == "protocol_failure", ]
  expect_equal(protocol$estimate, 0)
  across <- out[out$comparison == "suits_swap-suits_cycle3" & out$metric == "label_agreement", ]
  expect_equal(across$estimate, -1)
})

test_that("saved sensitivity results preserve completed counts and key effects", {
  root <- file.path(project_root, "data/derived/revision/sensitivity")
  results <- read.csv(file.path(root, "results.csv"), stringsAsFactors = FALSE)
  summary <- read.csv(file.path(root, "summary_by_model_representation.csv"), stringsAsFactors = FALSE)
  contrasts <- read.csv(file.path(root, "transformation_contrasts.csv"), stringsAsFactors = FALSE)
  usage <- read.csv(file.path(root, "usage_by_model.csv"), stringsAsFactors = FALSE)
  expect_equal(nrow(results), 7200L)
  expect_equal(anyDuplicated(results$request_id), 0L)
  expect_true(all(table(results$model_id) == 1440L))
  gemma <- summary[summary$model_id == "gemma2-2b" & summary$representation == "action_order_rev" &
                     summary$metric == "mr_all_case", ]
  expect_equal(gemma$estimate, 0.4125)
  flash <- contrasts[contrasts$model_id == "deepseek-flash" &
                       contrasts$comparison == "suits_swap-suits_cycle3" &
                       contrasts$metric == "mr_all_case", ]
  expect_equal(flash$estimate, -0.0541666666666667, tolerance = 1e-12)
  expect_equal(usage$opendesign_go_usd[usage$model_id == "gpt-6-sol"], 0.6023997,
               tolerance = 1e-8)
})
