hosted_native_matrix <- function(native_matrix, model_ids = names(hosted_api_models())) {
  baseline <- native_matrix[native_matrix$model_id == "deepseek-flash", , drop = FALSE]
  if (!nrow(baseline)) stop("Native DeepSeek baseline rows not found.", call. = FALSE)
  if (!length(model_ids) || anyDuplicated(model_ids)) stop("model_ids must be unique.", call. = FALSE)
  unknown <- setdiff(model_ids, names(hosted_api_models()))
  if (length(unknown)) stop("Unknown hosted models: ", paste(unknown, collapse = ", "), call. = FALSE)
  chunks <- lapply(model_ids, function(model_id) {
    rows <- baseline
    rows$request_id <- sub("::deepseek-flash::", paste0("::", model_id, "::"),
                           rows$request_id, fixed = TRUE)
    rows$model_id <- model_id
    rows
  })
  matrix <- do.call(rbind, chunks)
  rownames(matrix) <- NULL
  validate_pilot_matrix(matrix, expected_rows = NULL)
  matrix
}

select_main_calibration <- function(sampled, n_preflop = 15L, n_postflop = 45L,
                                    seed = 20261026L) {
  selected <- pilot_sample_states(sampled$preflop, sampled$postflop,
                                  n_preflop = n_preflop, n_postflop = n_postflop,
                                  seed = seed)
  all_states <- if (is.null(sampled$states)) c(sampled$preflop, sampled$postflop) else sampled$states
  original_ids <- vapply(all_states, function(state) state$id, character(1))
  selected_ids <- vapply(selected$states, function(state) state$id, character(1))
  if (anyDuplicated(selected_ids) || !all(selected_ids %in% original_ids)) {
    stop("Calibration states must be unique members of the formal sample.", call. = FALSE)
  }
  selected
}

main_increment_shard <- function(matrix, calibration_ids, shard_index = 1L, shard_count = 2L) {
  shard_index <- as.integer(shard_index)
  shard_count <- as.integer(shard_count)
  if (length(shard_index) != 1L || length(shard_count) != 1L ||
      is.na(shard_index) || is.na(shard_count) || shard_count < 1L ||
      shard_index < 1L || shard_index > shard_count) {
    stop("Invalid shard index/count.", call. = FALSE)
  }
  increment <- matrix[!matrix$state_id %in% calibration_ids, , drop = FALSE]
  states <- sort(unique(increment$state_id))
  assignment <- (seq_along(states) - 1L) %% shard_count + 1L
  selected <- states[assignment == shard_index]
  rows <- increment[increment$state_id %in% selected, , drop = FALSE]
  rownames(rows) <- NULL
  rows
}

main_pending_from_main_checkpoint <- function(matrix, checkpoint_path) {
  completed <- completed_request_ids(checkpoint_path)
  matrix[!matrix$request_id %in% completed, , drop = FALSE]
}

main_usage_summary <- function(details, target_calls = 3600L) {
  if (!nrow(details)) return(data.frame())
  chunks <- lapply(split(details, details$model_id), function(x) {
    n <- nrow(x)
    cost <- if (all(is.na(x$cost))) NA_real_ else sum(x$cost, na.rm = TRUE)
    data.frame(
      model_id = x$model_id[1L], n_calls = n,
      n_completed = sum(x$status == "completed"),
      n_parsed = sum(x$parse_status == "ok"),
      n_truncated = sum(!is.na(x$finish_reason) & x$finish_reason == "length"),
      n_empty = sum(is.na(x$response_text) | !nzchar(x$response_text)),
      prompt_tokens = sum(x$prompt_tokens, na.rm = TRUE),
      completion_tokens = sum(x$completion_tokens, na.rm = TRUE),
      reasoning_tokens = sum(x$reasoning_tokens, na.rm = TRUE),
      cached_tokens = sum(x$cached_tokens, na.rm = TRUE),
      reported_cost = cost,
      projected_full_calls = as.integer(target_calls),
      projected_full_prompt_tokens = as.numeric(sum(x$prompt_tokens, na.rm = TRUE)) * target_calls / n,
      projected_full_completion_tokens = as.numeric(sum(x$completion_tokens, na.rm = TRUE)) * target_calls / n,
      projected_full_reasoning_tokens = as.numeric(sum(x$reasoning_tokens, na.rm = TRUE)) * target_calls / n,
      projected_full_reported_cost = if (is.na(cost)) NA_real_ else cost * target_calls / n,
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_model_mismatches <- function(details) {
  actual <- function(x) !is.na(x) & nzchar(x)
  matches <- vapply(seq_len(nrow(details)), function(i) {
    expected <- details$model_id[i]
    candidates <- c(details$actual_model[i], details$resolved_model[i])
    candidates <- candidates[actual(candidates)]
    !length(candidates) || any(candidates == expected | endsWith(candidates, paste0("/", expected)))
  }, logical(1))
  details[!matches, , drop = FALSE]
}
