test_that("variance decomposition returns normalized components", {
  skip_if_not_installed("lme4")
  set.seed(123)
  grid <- expand.grid(
    state_id = paste0("s", 1:24),
    model_id = paste0("m", 1:4),
    representation = c("original", "suits", "chips", "json"),
    stringsAsFactors = FALSE
  )
  grid$label_agreement <- stats::rbinom(nrow(grid), 1, 0.5)
  grid$mr_all_case <- stats::rbinom(nrow(grid), 1, 0.5)
  components <- fit_variance_decomposition(grid, "label_agreement", max_eval = 1000)
  expect_true("Residual" %in% components$grp)
  expect_true(any(components$grp != "Residual"))
  expect_equal(anyDuplicated(paste(components$outcome, components$grp)), 0L)
  expect_equal(sum(components$percent), 100, tolerance = 1e-6)
  expect_true(all(components$n == nrow(grid)))
  mr_components <- fit_variance_decomposition(grid, "mr_all_case", max_eval = 1000)
  expect_equal(unique(mr_components$outcome), "mr_all_case")
  expect_true(all(mr_components$n == sum(grid$representation != "original")))
  expect_equal(sum(mr_components$percent), 100, tolerance = 1e-6)
})
