test_that("Kimi requests enable low-effort thinking", {
  config <- hosted_api_models()[["k3.1-pro"]]
  body <- build_hosted_api_request("Return fold", config)
  expect_equal(body$model, "k3.1-pro")
  expect_equal(body$thinking$type, "enabled")
  expect_equal(body$thinking$effort, "low")
  expect_equal(body$max_tokens, 8192L)
  expect_false(body$stream)
})

test_that("hosted request overrides only supplied options", {
  config <- hosted_api_models()[["gpt-6-luna"]]
  body <- build_hosted_api_request("Return call", config, list(max_tokens = 256L))
  expect_equal(body$max_tokens, 256L)
  expect_equal(body$messages[[1L]]$content, "Return call")
  expect_false("thinking" %in% names(body))
})

test_that("empty choices and empty content are not accepted as final text", {
  result <- finalize_hosted_api_text(list(
    ok = TRUE, http_status = 200L, response = list(choices = list()),
    response_text = "{}", error = NULL, latency_ms = 1, attempts = 1L
  ))
  expect_false(result$ok)
  expect_true(nzchar(result$parse_error))
  result$ok <- TRUE
  result$parse_error <- NULL
  result$response <- list(choices = list(list(message = list(content = ""))))
  result <- finalize_hosted_api_text(result)
  expect_false(result$ok)
  expect_true(nzchar(result$parse_error))
})

test_that("smoke matrix uses paired preflop and postflop native states", {
  baseline <- data.frame(
    request_id = c("p::original::deepseek-flash::r01", "p::suits::deepseek-flash::r01",
                   "p::chips::deepseek-flash::r01", "p::original::deepseek-flash::r02",
                   "f::original::deepseek-flash::r01", "f::suits::deepseek-flash::r01",
                   "f::chips::deepseek-flash::r01"),
    state_id = c(rep("p", 4), rep("f", 3)), model_id = "deepseek-flash",
    prompt_family = "pokerbench-native",
    representation = c("original", "suits", "chips", "original", "original", "suits", "chips"),
    repeat_index = c(1, 1, 1, 2, 1, 1, 1), prompt = "prompt",
    expected_label = "fold", available_moves = "call | fold", output_relation = "identity",
    scale_factor = 1, suit_permutation = "", phase = c(rep("preflop", 4), rep("postflop", 3)),
    evaluation_at = "Preflop", stringsAsFactors = FALSE
  )
  matrix <- hosted_smoke_matrix(baseline, "k3.1-pro")
  expect_equal(nrow(matrix), 6L)
  expect_equal(unique(matrix$model_id), "k3.1-pro")
  expect_equal(sort(unique(matrix$state_id)), c("f", "p"))
  expect_false(any(matrix$repeat_index == 2L))
})
