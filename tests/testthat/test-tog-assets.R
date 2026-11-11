test_that("TOG model labels cover the final panel", {
  expect_length(tog_model_labels(), 10L)
  expect_equal(tog_model_label("qwen25-3b"), "Qwen2.5-3B")
  expect_equal(tog_model_label("unknown"), "unknown")
})

test_that("LaTeX table text escapes data characters", {
  expect_equal(tog_escape("a_b%"), "a\\_b\\%")
  expect_equal(tog_effect(0.1), "+10.00")
  expect_equal(tog_percent(0.125), "12.5")
})

test_that("significant effects receive a plain-text marker", {
  data <- data.frame(estimate = 0.1, ci_lower = 0.05, ci_upper = 0.15,
                     p_holm = c(0.01, 0.2))
  data <- rbind(data, data)
  expect_match(tog_effect_cell(data, 1), "\\*$")
  expect_no_match(tog_effect_cell(data, 2), "\\*$")
})
