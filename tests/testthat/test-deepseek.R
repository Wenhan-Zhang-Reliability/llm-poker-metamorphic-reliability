test_that("DeepSeek request uses flash and disables thinking", {
  body <- build_deepseek_request("Return fold")
  expect_equal(body$model, "deepseek-flash")
  expect_equal(body$thinking$type, "disabled")
  expect_equal(body$max_tokens, 32L)
  expect_false("top_p" %in% names(body))
  expect_equal(body$messages[[1]]$content, "Return fold")
})

test_that("missing DeepSeek key fails without exposing a value", {
  old <- Sys.getenv("DEEPSEEK_API_KEY", unset = NA_character_)
  old_option <- getOption("deepseek.read_windows_env", TRUE)
  Sys.unsetenv("DEEPSEEK_API_KEY")
  options(deepseek.read_windows_env = FALSE)
  on.exit({
    if (!is.na(old)) Sys.setenv(DEEPSEEK_API_KEY = old)
    options(deepseek.read_windows_env = old_option)
  }, add = TRUE)
  error <- expect_error(deepseek_api_key(), "DEEPSEEK_API_KEY is not set")
  expect_false(grepl("sk-", conditionMessage(error), fixed = TRUE))
})

test_that("DeepSeek-style response extracts final content", {
  response <- list(
    choices = list(list(
      message = list(role = "assistant", content = "fold", reasoning_content = "hidden reasoning"),
      finish_reason = "stop"
    )),
    usage = list(prompt_tokens = 10, completion_tokens = 1, total_tokens = 11)
  )
  expect_equal(extract_chat_text(response), "fold")
})

test_that("DeepSeek matrix rewrites baseline model ids", {
  matrix <- data.frame(
    request_id = c("s1::original::qwen25-0.5b::r01", "s1::original::qwen25-1.5b::r01"),
    state_id = "s1", model_id = c("qwen25-0.5b", "qwen25-1.5b"),
    representation = "original", repeat_index = 1,
    prompt = "prompt", expected_label = "fold", available_moves = "call | fold",
    output_relation = "identity", scale_factor = 1, suit_permutation = "",
    phase = "preflop", evaluation_at = "Preflop", stringsAsFactors = FALSE
  )
  rewritten <- deepseek_pilot_matrix(matrix)
  expect_equal(nrow(rewritten), 1L)
  expect_equal(rewritten$model_id, "deepseek-flash")
  expect_equal(rewritten$request_id, "s1::original::deepseek-flash::r01")
})

test_that("DeepSeek Pro uses the official id with non-thinking action output", {
  body <- build_deepseek_request("Return fold", model_id = "deepseek-v4-pro")
  expect_equal(body$model, "deepseek-v4-pro")
  expect_equal(body$thinking$type, "disabled")
  expect_equal(body$max_tokens, 32L)
  native <- data.frame(
    request_id = "s1::native-original::deepseek-flash::r01", state_id = "s1",
    model_id = "deepseek-flash", representation = "original", repeat_index = 1,
    prompt = "prompt", expected_label = "fold", available_moves = "call | fold",
    output_relation = "identity", scale_factor = 1, suit_permutation = "",
    stringsAsFactors = FALSE
  )
  rewritten <- deepseek_native_matrix(native)
  expect_equal(rewritten$model_id, "deepseek-v4-pro")
  expect_equal(rewritten$request_id, "s1::native-original::deepseek-v4-pro::r01")
})
