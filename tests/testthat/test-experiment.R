test_that("pilot matrix can be written and reread as CSV", {
  fixtures <- make_pilot_state_set(2, 2)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 2, 2, seed = 1)
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models()[1:2, , drop = FALSE],
                                     repeats = 1)
  path <- tempfile(fileext = ".csv")
  expect_equal(write_pilot_matrix(pilot_matrix, path), path)
  restored <- utils::read.csv(path, stringsAsFactors = FALSE, check.names = FALSE)
  expect_equal(nrow(restored), nrow(pilot_matrix))
  expect_setequal(restored$request_id, pilot_matrix$request_id)
  expect_equal(restored$prompt[1], pilot_matrix$prompt[1])
})

test_that("checkpoint append is idempotent for completed requests", {
  path <- tempfile(fileext = ".jsonl")
  records <- data.frame(request_id = c("a", "b"), status = "completed",
                        action = c("Call", "Fold"), stringsAsFactors = FALSE)
  first <- append_pilot_checkpoint(records, path)
  second <- append_pilot_checkpoint(records, path)
  expect_equal(first$appended, 2L)
  expect_equal(second$appended, 0L)
  expect_equal(second$skipped, 2L)
  expect_length(read_pilot_checkpoint(path), 2)
  expect_setequal(completed_request_ids(path), c("a", "b"))
  status <- pilot_checkpoint_status(c("a", "b", "c"), completed_request_ids(path))
  expect_equal(status$status, c("completed", "completed", "pending"))
  third <- append_pilot_checkpoint(data.frame(request_id = "c", status = "completed"),
                                   path)
  expect_equal(third$appended, 1L)
  expect_length(read_pilot_checkpoint(path), 3)
})

test_that("checkpoint allows a failed request to be retried", {
  path <- tempfile(fileext = ".jsonl")
  append_pilot_checkpoint(data.frame(request_id = "a", status = "error"), path)
  expect_length(completed_request_ids(path), 0)
  retry <- append_pilot_checkpoint(data.frame(request_id = "a", status = "completed"), path)
  expect_equal(retry$appended, 1L)
  expect_equal(completed_request_ids(path), "a")
})

test_that("dry run validates the matrix and reports missing model files", {
  fixtures <- make_pilot_state_set(2, 2)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 2, 2, seed = 1)
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models(), repeats = 1)
  models <- pilot_models()
  models$path <- file.path(tempdir(), paste0(models$model_id, ".gguf"))
  expect_warning(
    result <- execute_pilot(pilot_matrix, models = models,
                            checkpoint_path = tempfile(fileext = ".jsonl"),
                            dry_run = TRUE, expected_rows = NULL),
    "missing"
  )
  expect_equal(result$status, "ok")
  expect_true(result$dry_run)
  expect_equal(result$n_requests, nrow(pilot_matrix))
  expect_equal(result$n_pending, nrow(pilot_matrix))
  expect_equal(result$n_planned, nrow(pilot_matrix))
  expect_setequal(result$missing_models, models$model_id)
})

test_that("dry run enforces the expected row count", {
  fixtures <- make_pilot_state_set(2, 2)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 2, 2, seed = 1)
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models(), repeats = 1)
  expect_error(execute_pilot(pilot_matrix, dry_run = TRUE, expected_rows = 6400),
               "expected 6400")
})

test_that("resume skips completed requests and limit caps the plan", {
  fixtures <- make_pilot_state_set(2, 2)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 2, 2, seed = 1)
  pilot_matrix <- build_pilot_matrix(sampled$states, pilot_models(), repeats = 1)
  path <- tempfile(fileext = ".jsonl")
  append_pilot_checkpoint(
    data.frame(request_id = pilot_matrix$request_id[1:3], status = "completed"),
    path
  )
  models <- pilot_models()
  models$path <- file.path(tempdir(), paste0(models$model_id, ".gguf"))
  result <- suppressWarnings(execute_pilot(
    pilot_matrix, models = models, checkpoint_path = path,
    dry_run = TRUE, resume = TRUE, limit = 2, expected_rows = NULL
  ))
  expect_equal(result$n_completed, 3)
  expect_equal(result$n_pending, nrow(pilot_matrix) - 3)
  expect_equal(result$n_planned, 2)
})

test_that("real execution fails clearly instead of starting a server", {
  fixtures <- make_pilot_state_set(1, 1)
  sampled <- pilot_sample_states(fixtures$preflop, fixtures$postflop, 1, 1, seed = 1)
  models <- pilot_models()[1, , drop = FALSE]
  models$path <- tempfile(fileext = ".gguf")
  writeLines("stub", models$path)
  pilot_matrix <- build_pilot_matrix(sampled$states, models, repeats = 1)
  expect_error(
    execute_pilot(pilot_matrix, models = models, checkpoint_path = tempfile(),
                  dry_run = FALSE, expected_rows = NULL),
    "not been implemented"
  )
})
