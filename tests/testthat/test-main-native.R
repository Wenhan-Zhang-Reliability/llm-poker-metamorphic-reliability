test_that("hosted native matrix rewrites every baseline repeat", {
  baseline <- data.frame(
    request_id = c("s1::native-original::deepseek-flash::r01", "s1::native-original::deepseek-flash::r02"),
    state_id = "s1", model_id = "deepseek-flash", prompt_family = "pokerbench-native",
    representation = "original", repeat_index = c(1, 2), prompt = "prompt",
    expected_label = "fold", available_moves = "call | fold", output_relation = "identity",
    scale_factor = 1, suit_permutation = "", phase = "preflop", evaluation_at = "Preflop",
    stringsAsFactors = FALSE
  )
  matrix <- hosted_native_matrix(baseline, c("k3.1-pro", "gpt-6-luna"))
  expect_equal(nrow(matrix), 4L)
  expect_equal(matrix$model_id, rep(c("k3.1-pro", "gpt-6-luna"), each = 2))
  expect_true(all(grepl("::k3.1-pro::|::gpt-6-luna::", matrix$request_id)))
  expect_equal(anyDuplicated(matrix$request_id), 0L)
})

test_that("main calibration is stratified and stays inside formal sample", {
  fixtures <- make_pilot_state_set(80, 240)
  calibration <- select_main_calibration(fixtures, 15, 45, seed = 99)
  expect_length(calibration$states, 60)
  expect_length(calibration$preflop, 15)
  expect_length(calibration$postflop, 45)
  formal_ids <- vapply(fixtures$preflop, function(x) x$id, character(1))
  selected_ids <- vapply(calibration$preflop, function(x) x$id, character(1))
  expect_true(all(selected_ids %in% formal_ids))
  expect_equal(sum(calibration$design$sampled), 60)
})

test_that("HTTP empty output is finalized but not parsed as an action", {
  row <- data.frame(
    request_id = "s1::native-original::k3.1-pro::r01", state_id = "s1", model_id = "k3.1-pro",
    representation = "original", repeat_index = 1, prompt = "prompt", expected_label = "fold",
    available_moves = "call | fold", output_relation = "identity", scale_factor = 1,
    suit_permutation = "", stringsAsFactors = FALSE
  )
  result <- list(ok = FALSE, http_status = 200L, text = NA_character_, response = list(),
                 error = NULL, parse_error = "No final text", latency_ms = 1, attempts = 1)
  record <- checkpoint_response_record(row, result, c("call", "fold"))
  expect_equal(record$status, "completed")
  expect_equal(record$parsed$status, "no_match")
})

test_that("full-increment shards exclude calibration and partition states", {
  matrix <- expand.grid(state_id = paste0("s", 1:8), representation = c("original", "suits"),
                        repeat_index = 1:2, stringsAsFactors = FALSE)
  matrix$model_id <- "k3.1-pro"
  first <- main_increment_shard(matrix, c("s1", "s2"), 1, 2)
  second <- main_increment_shard(matrix, c("s1", "s2"), 2, 2)
  expect_false(any(first$state_id %in% c("s1", "s2")))
  expect_false(any(second$state_id %in% c("s1", "s2")))
  expect_equal(length(intersect(first$state_id, second$state_id)), 0L)
  expect_setequal(c(first$state_id, second$state_id), paste0("s", 3:8))
  expect_equal(nrow(first) + nrow(second), nrow(matrix) - 8L)
})

test_that("shard resume also excludes requests completed in the main checkpoint", {
  checkpoint <- tempfile(fileext = ".jsonl")
  on.exit(unlink(checkpoint))
  append_pilot_checkpoint(list(list(request_id = "r1", status = "completed")), checkpoint)
  matrix <- data.frame(request_id = c("r1", "r2"), stringsAsFactors = FALSE)
  pending <- main_pending_from_main_checkpoint(matrix, checkpoint)
  expect_equal(pending$request_id, "r2")
})

test_that("usage summary keeps unknown cost unknown and projects tokens", {
  details <- data.frame(
    model_id = rep("m1", 2), status = "completed", parse_status = "ok",
    finish_reason = "stop", response_text = "fold", prompt_tokens = c(10, 20),
    completion_tokens = c(3, 5), reasoning_tokens = c(2, 3), cached_tokens = c(1, 2),
    cost = c(NA_real_, NA_real_), stringsAsFactors = FALSE
  )
  usage <- main_usage_summary(details, target_calls = 10L)
  expect_equal(usage$projected_full_prompt_tokens, 150)
  expect_equal(usage$projected_full_completion_tokens, 40)
  expect_true(is.na(usage$reported_cost))
})

test_that("detail binding preserves model-specific generation audit columns", {
  first <- data.frame(request_id = "r1", model_id = "m1", max_tokens = 8192L)
  second <- data.frame(request_id = "r2", model_id = "m2", max_tokens = 8192L,
                       thinking_effort = "low", stringsAsFactors = FALSE)
  combined <- bind_main_details(list(first, second))
  expect_equal(nrow(combined), 2L)
  expect_equal(combined$thinking_effort, c(NA, "low"))
  expect_equal(combined$max_tokens, c(8192L, 8192L))
})
