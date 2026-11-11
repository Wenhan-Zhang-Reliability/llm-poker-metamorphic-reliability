deepseek_pilot_matrix <- function(pilot_matrix, baseline_model = "qwen25-0.5b") {
  required <- c("request_id", "model_id")
  missing <- setdiff(required, names(pilot_matrix))
  if (length(missing)) stop("Pilot matrix is missing: ", paste(missing, collapse = ", "), call. = FALSE)
  matrix <- pilot_matrix[pilot_matrix$model_id == baseline_model, , drop = FALSE]
  if (!nrow(matrix)) stop("Baseline model rows not found in pilot matrix.", call. = FALSE)
  matrix$request_id <- sub(paste0("::", baseline_model, "::"), "::deepseek-flash::",
                           matrix$request_id, fixed = TRUE)
  matrix$model_id <- "deepseek-flash"
  validate_pilot_matrix(matrix, expected_rows = NULL)
  matrix
}

deepseek_native_matrix <- function(native_matrix, model_id = "deepseek-v4-pro") {
  matrix <- native_matrix[native_matrix$model_id == "deepseek-flash", , drop = FALSE]
  if (!nrow(matrix)) stop("Native DeepSeek baseline rows not found.", call. = FALSE)
  matrix$request_id <- sub("::deepseek-flash::", paste0("::", model_id, "::"),
                           matrix$request_id, fixed = TRUE)
  matrix$model_id <- model_id
  validate_pilot_matrix(matrix, expected_rows = NULL)
  matrix
}

execute_deepseek_pilot <- function(pilot_matrix,
                                   checkpoint_path = "data/derived/deepseek_pilot/checkpoint.jsonl",
                                   limit = NULL, resume = FALSE,
                                   progress_every = 25L, model_id = "deepseek-flash",
                                   max_tokens = 32L, thinking_type = "disabled") {
  validate_pilot_matrix(pilot_matrix, expected_rows = NULL)
  deepseek_api_key()
  completed <- completed_request_ids(checkpoint_path)
  pending <- if (isTRUE(resume)) {
    pilot_matrix[!pilot_matrix$request_id %in% completed, , drop = FALSE]
  } else {
    pilot_matrix
  }
  if (!is.null(limit)) {
    limit <- as.integer(limit)
    if (is.na(limit) || limit < 1L) stop("limit must be a positive integer.", call. = FALSE)
    pending <- utils::head(pending, limit)
  }
  if (!nrow(pending)) {
    return(list(n_planned = 0L, n_completed = 0L, n_errors = 0L, checkpoint_path = checkpoint_path))
  }
  n_completed <- 0L
  n_errors <- 0L
  for (i in seq_len(nrow(pending))) {
    row <- pending[i, , drop = FALSE]
    available_moves <- split_available_moves(row$available_moves)
    result <- deepseek_chat_text(row$prompt, model_id = model_id, max_tokens = max_tokens,
                                 thinking_type = thinking_type)
    record <- checkpoint_response_record(row, result, available_moves)
    append_pilot_checkpoint(record, checkpoint_path)
    if (identical(record$status, "completed")) {
      n_completed <- n_completed + 1L
    } else {
      n_errors <- n_errors + 1L
    }
    if (i %% progress_every == 0L || i == nrow(pending)) {
      cat(sprintf("%s %s %d/%d status=%s parse=%s\n", format(Sys.time(), "%H:%M:%S"),
                  model_id, i, nrow(pending), record$status, record$parsed$status))
    }
  }
  list(
    n_planned = nrow(pending), n_completed = n_completed, n_errors = n_errors,
    checkpoint_path = checkpoint_path
  )
}
