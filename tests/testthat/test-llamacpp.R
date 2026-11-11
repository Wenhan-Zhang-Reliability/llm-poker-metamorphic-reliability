test_that("chat request carries one user message and sampling parameters", {
  request <- build_chat_request("Choose one action.", temperature = 0.2,
                                top_p = 0.8, max_tokens = 16)
  expect_equal(length(request$messages), 1)
  expect_equal(request$messages[[1]]$role, "user")
  expect_equal(request$messages[[1]]$content, "Choose one action.")
  expect_equal(request$temperature, 0.2)
  expect_equal(request$top_p, 0.8)
  expect_equal(request$max_tokens, 16L)
  expect_false(request$stream)
  parsed <- jsonlite::fromJSON(jsonlite::toJSON(request, auto_unbox = TRUE),
                               simplifyVector = FALSE)
  expect_equal(parsed$messages[[1]]$content, "Choose one action.")
})

test_that("chat text is extracted from OpenAI and llama.cpp response shapes", {
  openai <- list(choices = list(list(message = list(role = "assistant", content = "Bet 20"))))
  expect_equal(extract_chat_text(openai), "Bet 20")
  expect_equal(extract_chat_text(jsonlite::toJSON(openai, auto_unbox = TRUE)), "Bet 20")
  native <- list(content = "Call")
  expect_equal(extract_chat_text(native), "Call")
  parts <- list(choices = list(list(message = list(content = list(list(text = "Bet "),
                                                                    list(text = "20"))))))
  expect_equal(extract_chat_text(parts), "Bet 20")
  expect_error(extract_chat_text(list(error = "boom")), "Cannot extract")
  expect_error(extract_chat_text("not json"), "not valid JSON")
})
