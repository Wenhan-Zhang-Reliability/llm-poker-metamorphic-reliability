make_ablation_pair <- function() {
  baseline <- data.frame(
    request_id = paste0("b", 1:6), state_id = "s1", model_id = "m1",
    prompt_family = "pokerbench-native", representation = rep(c("original", "suits", "chips"), each = 2),
    repeat_index = rep(c(1, 2), 3), parse_status = c("ok", "ok", "ok", "no_match", "ok", "ok"),
    parsed_action = c("fold", "fold", "fold", NA, "raise 4", "raise 4"),
    expected_label = "fold", label_agreement = c(TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
    mr_consistent = c(TRUE, TRUE, TRUE, NA, FALSE, FALSE),
    output_relation = rep(c("identity", "identity", "chips"), each = 2),
    scale_factor = rep(c(1, 1, 2), each = 2), available_moves = "fold | raise 2",
    phase = "preflop", evaluation_at = "Preflop", stringsAsFactors = FALSE
  )
  treatment <- baseline
  treatment$request_id <- paste0("t", 1:6)
  treatment$prompt_family <- "pokerbench-native-invariance-hint"
  treatment$parse_status <- "ok"
  treatment$parsed_action <- "fold"
  treatment$label_agreement <- TRUE
  treatment$mr_consistent <- TRUE
  list(baseline = baseline, treatment = treatment)
}

test_that("ablation contrast is treatment minus baseline on matched rows", {
  pair <- make_ablation_pair()
  paired <- ablation_paired_data(pair$baseline, pair$treatment, "mr_all_case", "m1",
                                 c("suits", "chips"))
  expect_equal(nrow(paired), 4L)
  expect_equal(mean(paired$baseline), 0.25)
  expect_equal(paired$treatment, rep(1, 4L))
  expect_equal(mean(paired$delta), 0.75)
  contrast <- ablation_cluster_bootstrap(pair$baseline, pair$treatment, "mr_all_case", "m1",
                                         c("suits", "chips"), n_boot = 20, seed = 1)
  expect_equal(contrast$estimate, 0.75)
  expect_equal(contrast$direction, "treatment_minus_baseline")
})

test_that("parse-failure contrast uses all representations", {
  pair <- make_ablation_pair()
  contrast <- ablation_model_contrasts(pair$baseline, pair$treatment, "parse_failure", "m1",
                                       n_boot = 20, seed = 1)
  expect_equal(contrast$n_pairs, 6L)
  expect_equal(contrast$baseline, 1 / 6)
  expect_equal(contrast$treatment, 0)
  expect_equal(contrast$estimate, -1 / 6)
  expect_equal(contrast$p_holm, contrast$p_value)
})

test_that("ablation repeat summary preserves all-case and conditional metrics", {
  pair <- make_ablation_pair()
  summary <- ablation_repeat_summary(pair$baseline)
  expect_equal(nrow(summary), 3L)
  expect_setequal(summary$representation, c("original", "suits", "chips"))
  expect_true(all(c("repeat_all_case", "repeat_conditional") %in% names(summary)))
})
