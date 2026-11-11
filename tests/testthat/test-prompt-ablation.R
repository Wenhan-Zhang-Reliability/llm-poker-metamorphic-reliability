test_that("ablation instructions are inserted before the final action marker", {
  base <- render_pokerbench_native_prompt(make_pilot_state_set(1, 0)$preflop[[1L]])
  hint <- render_prompt_ablation(base, "invariance-hint")
  strict <- render_prompt_ablation(base, "strict-output")
  expect_true(grepl("representation-only changes", hint, fixed = TRUE))
  expect_true(grepl("Output exactly one action", strict, fixed = TRUE))
  expect_equal(lengths(regmatches(hint, gregexpr("Your optimal action is:", hint, fixed = TRUE))), 1L)
  expect_true(endsWith(hint, "Your optimal action is:"))
  expect_true(grepl("(?s)representation-only changes.*Your optimal action is:", hint, perl = TRUE))
})

test_that("ablation matrix preserves design and creates isolated request IDs", {
  old <- setwd(project_root)
  on.exit(setwd(old))
  baseline <- main_model_ablation_baseline("qwen25-3b")
  matrix <- build_prompt_ablation_matrix("qwen25-3b", "invariance-hint")
  expect_equal(nrow(matrix), 3600L)
  expect_equal(anyDuplicated(matrix$request_id), 0L)
  expect_true(all(matrix$request_id != baseline$request_id))
  expect_true(all(matrix$prompt_family == "pokerbench-native-invariance-hint"))
  expect_equal(matrix$expected_label, baseline$expected_label)
  expect_equal(matrix$available_moves, baseline$available_moves)
  expect_true(all(matrix$prompt != baseline$prompt))
  expect_equal(nrow(prompt_ablation_mode_matrix(matrix, "smoke")), 6L)
  expect_equal(nrow(prompt_ablation_mode_matrix(matrix, "calibration")), 360L)
})

test_that("strict-output panel targets the five format-failure models", {
  expect_setequal(prompt_ablation_models("strict-output"),
                  c("qwen25-3b", "gemma2-2b", "k3.1-pro", "claude-haiku-5.5", "claude-sonnet-5.5"))
  expect_length(prompt_ablation_models("invariance-hint"), 10L)
})

test_that("ablation audit preserves local NA audits and validates hosted generation", {
  matrix <- data.frame(request_id = c("r1", "r2"), model_id = c("qwen25-3b", "k3.1-pro"),
                       stringsAsFactors = FALSE)
  details <- data.frame(
    request_id = c("r1", "r2"), model_id = c("qwen25-3b", "k3.1-pro"),
    status = "completed", parse_status = c("no_match", "ok"), finish_reason = "stop",
    response_text = c("unknown", "fold"), actual_model = c(NA, "k3.1-pro"),
    resolved_model = NA, max_tokens = c(NA, 8192), thinking_effort = c(NA, "low"),
    prompt_tokens = c(10, 20), completion_tokens = c(2, 3), cost = NA_real_,
    stringsAsFactors = FALSE
  )
  audit <- prompt_ablation_audit(matrix, details)
  expect_equal(audit$missing, c(0L, 0L))
  expect_equal(audit$parse_failures, c(1L, 0L))
  expect_true(is.na(audit$routing_mismatches[1L]))
  expect_true(is.na(audit$generation_mismatches[1L]))
  expect_equal(audit$routing_mismatches[2L], 0L)
  expect_equal(audit$generation_mismatches[2L], 0L)
})
