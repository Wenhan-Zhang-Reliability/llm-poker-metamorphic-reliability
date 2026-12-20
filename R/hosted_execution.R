execute_hosted_api <- function(matrix, checkpoint_path, resume = FALSE,
                               request_options = list(), progress_every = 1L,
                               max_consecutive_errors = 3L, timeout_seconds = 180) {
  validate_pilot_matrix(matrix, expected_rows = NULL)
  unknown <- setdiff(unique(matrix$model_id), names(hosted_api_models()))
  if (length(unknown)) stop("Unknown hosted models: ", paste(unknown, collapse = ", "), call. = FALSE)
  completed <- completed_request_ids(checkpoint_path)
  pending <- if (isTRUE(resume)) {
    matrix[!matrix$request_id %in% completed, , drop = FALSE]
  } else {
    matrix
  }
  if (!nrow(pending)) {
    return(list(n_planned = 0L, n_completed = 0L, n_errors = 0L, checkpoint_path = checkpoint_path))
  }
  n_completed <- 0L
  n_errors <- 0L
  aborted <- FALSE
  for (model_id in unique(pending$model_id)) {
    model_rows <- pending[pending$model_id == model_id, , drop = FALSE]
    consecutive_errors <- 0L
    for (i in seq_len(nrow(model_rows))) {
      row <- model_rows[i, , drop = FALSE]
      available_moves <- split_available_moves(row$available_moves)
      result <- hosted_api_chat_text(row$prompt, model_id, request_options = request_options,
                                     timeout_seconds = timeout_seconds)
      record <- checkpoint_response_record(row, result, available_moves)
      append_pilot_checkpoint(record, checkpoint_path)
      if (identical(record$status, "completed")) {
        n_completed <- n_completed + 1L
        consecutive_errors <- 0L
      } else {
        n_errors <- n_errors + 1L
        consecutive_errors <- consecutive_errors + 1L
      }
      if (i %% progress_every == 0L || i == nrow(model_rows)) {
        cat(sprintf("%s %s %d/%d status=%s parse=%s\n", format(Sys.time(), "%H:%M:%S"),
                    model_id, i, nrow(model_rows), record$status, record$parsed$status))
      }
      if (consecutive_errors >= max_consecutive_errors) {
        warning("Stopping ", model_id, " after ", consecutive_errors, " consecutive API errors.", call. = FALSE)
        aborted <- TRUE
        break
      }
    }
    if (aborted) break
  }
  list(
    n_planned = nrow(pending), n_completed = n_completed, n_errors = n_errors,
    aborted = aborted, checkpoint_path = checkpoint_path
  )
}

hosted_smoke_matrix <- function(native_matrix, model_ids = names(hosted_api_models())) {
  baseline <- native_matrix[native_matrix$model_id == "deepseek-flash" &
                            native_matrix$repeat_index == 1L, , drop = FALSE]
  if (!nrow(baseline)) stop("Native DeepSeek baseline rows not found.", call. = FALSE)
  state_phase <- baseline[c("state_id", "phase")]
  state_phase <- state_phase[!duplicated(state_phase$state_id), , drop = FALSE]
  selected <- unlist(lapply(c("preflop", "postflop"), function(phase) {
    rows <- state_phase$state_id[state_phase$phase == phase]
    if (!length(rows)) stop("No native state for phase: ", phase, call. = FALSE)
    rows[1L]
  }))
  baseline <- baseline[baseline$state_id %in% selected, , drop = FALSE]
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

hosted_smoke_details <- function(checkpoint_path, records = NULL) {
  if (is.null(records)) records <- read_pilot_checkpoint(checkpoint_path)
  if (!length(records)) return(data.frame())
  ids <- vapply(records, function(record) record$request_id, character(1))
  records <- records[!duplicated(ids, fromLast = TRUE)]
  rows <- lapply(records, function(record) {
    raw <- record$response$raw
    choice <- if (!is.null(raw$choices) && length(raw$choices)) raw$choices[[1L]] else list()
    usage <- record$response$usage
    value <- function(x) if (is.null(x)) NA_character_ else as.character(x)[1L]
    numeric_value <- function(x) if (is.null(x)) NA_real_ else as.numeric(x)[1L]
    cached_tokens <- usage$cached_tokens
    if (is.null(cached_tokens)) cached_tokens <- usage$prompt_tokens_details$cached_tokens
    if (is.null(cached_tokens)) cached_tokens <- usage$prompt_cache_hit_tokens
    data.frame(
      request_id = record$request_id,
      model_id = record$request$model_id,
      state_id = record$request$state_id,
      representation = record$request$representation,
      status = record$status,
      http_status = numeric_value(record$response$http_status),
      latency_ms = numeric_value(record$response$latency_ms),
      parse_status = value(record$parsed$status),
      response_text = value(record$response$text),
      finish_reason = value(choice$finish_reason),
      actual_model = value(raw$model),
      resolved_model = value(raw$extra_fields$resolved_model_used),
      provider = value(raw$extra_fields$provider),
      max_tokens = numeric_value(record$response$generation$max_tokens),
      thinking_type = value(record$response$generation$thinking$type),
      thinking_effort = value(record$response$generation$thinking$effort),
      temperature = numeric_value(record$response$generation$temperature),
      prompt_tokens = numeric_value(usage$prompt_tokens),
      completion_tokens = numeric_value(usage$completion_tokens),
      reasoning_tokens = numeric_value(usage$completion_tokens_details$reasoning_tokens),
      cached_tokens = numeric_value(cached_tokens),
      cost = numeric_value(usage$cost$total_cost),
      error = value(record$response$error),
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, rows)
}
