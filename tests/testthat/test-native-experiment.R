test_that("native matrix has the intended dimensions and metadata", {
  second_state <- transform_suits(make_fixture_state(), c(c="d", d="h", h="s", s="c"))
  second_state$id <- "fixture-0002"
  states <- list(make_fixture_state(), second_state)
  models <- data.frame(model_id = c("m1", "m2"), stringsAsFactors = FALSE)
  matrix <- build_native_matrix(states, models, repeats = 2)
  expect_equal(nrow(matrix), 24L)
  expect_true(all(matrix$prompt_family == "pokerbench-native"))
  expect_equal(sort(unique(matrix$representation)), c("chips", "original", "suits"))
  expect_equal(anyDuplicated(matrix$request_id), 0L)
  expect_silent(validate_pilot_matrix(matrix))
})

test_that("MR grouping respects prompt family", {
  matrix <- data.frame(
    request_id = c("s1::canonical::m1::r1", "s1::canonical::m1::r2",
                   "s1::native::m1::r1", "s1::native::m1::r2"),
    state_id = "s1", model_id = "m1",
    prompt_family = c("canonical", "canonical", "native", "native"),
    representation = c("original", "suits", "original", "suits"),
    repeat_index = 1,
    prompt = "prompt", expected_label = "fold", available_moves = "call | fold",
    output_relation = "identity", scale_factor = 1, suit_permutation = "",
    phase = "preflop", evaluation_at = "Preflop", stringsAsFactors = FALSE
  )
  actions <- c("fold", "call", "call", "call")
  records <- lapply(seq_along(actions), function(i) {
    list(
      request_id = matrix$request_id[i], status = "completed",
      response = list(text = actions[i], http_status = 200, latency_ms = 1, attempts = 1),
      parsed = parse_model_action(actions[i], c("call", "fold"))
    )
  })
  path <- tempfile(fileext = ".jsonl")
  append_pilot_checkpoint(records, path)
  results <- checkpoint_to_pilot_results(path, matrix)
  native_suits <- results$prompt_family == "native" & results$representation == "suits"
  canonical_suits <- results$prompt_family == "canonical" & results$representation == "suits"
  expect_true(results$mr_consistent[native_suits])
  expect_false(results$mr_consistent[canonical_suits])
})
