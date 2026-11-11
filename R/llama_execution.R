split_available_moves <- function(x) {
  strsplit(x, " | ", fixed = TRUE)[[1]]
}

checkpoint_response_record <- function(row, result, available_moves) {
  text <- if (is.null(result$text)) NA_character_ else result$text
  http_completed <- length(result$http_status) == 1L && !is.na(result$http_status) &&
    result$http_status >= 200L && result$http_status < 300L
  finalized <- isTRUE(result$ok) || http_completed
  parsed <- if (finalized) {
    parse_model_action(text, available_moves)
  } else {
    list(status = "error", action = NA_character_, matched_candidates = character(),
         match_type = NA_character_)
  }
  list(
    request_id = row$request_id,
    status = if (finalized) "completed" else "error",
    timestamp_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
    request = list(
      state_id = row$state_id,
      model_id = row$model_id,
      representation = row$representation,
      repeat_index = row$repeat_index,
      prompt = row$prompt,
      expected_label = row$expected_label,
      available_moves = available_moves,
      output_relation = row$output_relation,
      scale_factor = row$scale_factor,
      suit_permutation = row$suit_permutation
    ),
    response = list(
      http_status = result$http_status,
      latency_ms = result$latency_ms,
      attempts = result$attempts,
      text = text,
      raw = result$response,
      error = result$error,
      parse_error = result$parse_error,
      usage = if (is.null(result$response$usage)) NULL else result$response$usage,
      generation = result$generation,
      timings = if (is.null(result$response$timings)) NULL else result$response$timings
    ),
    parsed = parsed
  )
}

execute_pilot_llamacpp <- function(pilot_matrix, models = pilot_models(),
                                   checkpoint_path = "data/derived/pilot/checkpoint.jsonl",
                                   limit = NULL, resume = FALSE, base_port = 18080L,
                                   progress_every = 25L) {
  validate_pilot_matrix(pilot_matrix, expected_rows = NULL)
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
  for (model_id in intersect(models$model_id, unique(pending$model_id))) {
    model_rows <- pending[pending$model_id == model_id, , drop = FALSE]
    model <- as.list(models[models$model_id == model_id, , drop = FALSE][1L, ])
    port <- base_port + match(model_id, models$model_id) - 1L
    server <- NULL
    tryCatch({
      server <- start_llama_server(model, port = port)
      for (i in seq_len(nrow(model_rows))) {
        row <- model_rows[i, , drop = FALSE]
        available_moves <- split_available_moves(row$available_moves)
        result <- llama_chat_text(server, row$prompt)
        record <- checkpoint_response_record(row, result, available_moves)
        append_pilot_checkpoint(record, checkpoint_path)
        if (identical(record$status, "completed")) {
          n_completed <- n_completed + 1L
        } else {
          n_errors <- n_errors + 1L
        }
        if (i %% progress_every == 0L || i == nrow(model_rows)) {
          cat(sprintf("%s %s %d/%d\n", format(Sys.time(), "%H:%M:%S"), model_id, i, nrow(model_rows)))
        }
      }
    }, finally = {
      if (!is.null(server)) stop_llama_server(server)
    })
  }
  list(
    n_planned = nrow(pending), n_completed = n_completed, n_errors = n_errors,
    checkpoint_path = checkpoint_path
  )
}

latest_checkpoint_records <- function(path) {
  records <- read_pilot_checkpoint(path)
  if (!length(records)) return(list())
  completed <- Filter(function(record) checkpoint_record_completed(record), records)
  ids <- vapply(completed, function(record) as.character(record$request_id), character(1))
  completed[!duplicated(ids, fromLast = TRUE)]
}

checkpoint_to_pilot_results <- function(checkpoint_path, pilot_matrix) {
  records <- latest_checkpoint_records(checkpoint_path)
  if (!length(records)) stop("No completed checkpoint records.", call. = FALSE)
  rows <- lapply(records, function(record) {
    data.frame(
      request_id = record$request_id,
      parse_status = record$parsed$status,
      parsed_action = ifelse(is.null(record$parsed$action), NA_character_, record$parsed$action),
      match_type = ifelse(is.null(record$parsed$match_type), NA_character_, record$parsed$match_type),
      response_text = ifelse(is.null(record$response$text), NA_character_, record$response$text),
      http_status = ifelse(is.null(record$response$http_status), NA_integer_, record$response$http_status),
      latency_ms = ifelse(is.null(record$response$latency_ms), NA_real_, record$response$latency_ms),
      prompt_tokens = ifelse(is.null(record$response$usage$prompt_tokens), NA_integer_, record$response$usage$prompt_tokens),
      completion_tokens = ifelse(is.null(record$response$usage$completion_tokens), NA_integer_, record$response$usage$completion_tokens),
      total_tokens = ifelse(is.null(record$response$usage$total_tokens), NA_integer_, record$response$usage$total_tokens),
      stringsAsFactors = FALSE
    )
  })
  responses <- do.call(rbind, rows)
  required <- c("request_id", "state_id", "model_id", "representation", "repeat_index",
                "phase", "evaluation_at", "expected_label", "available_moves", "output_relation",
                "scale_factor")
  if ("prompt_family" %in% names(pilot_matrix)) required <- c(required, "prompt_family")
  results <- merge(pilot_matrix[required], responses, by = "request_id", all = FALSE)
  results$label_agreement <- vapply(seq_len(nrow(results)), function(i) {
    identical(results$parse_status[i], "ok") &&
      actions_equal(results$parsed_action[i], results$expected_label[i])
  }, logical(1))
  results$legal <- results$parse_status == "ok"
  results$mr_consistent <- NA
  prompt_family <- if ("prompt_family" %in% names(results)) results$prompt_family else "canonical-compact"
  groups <- split(seq_len(nrow(results)), paste(prompt_family, results$state_id, results$model_id,
                                                results$repeat_index, sep = "\r"))
  for (indices in groups) {
    original_index <- indices[results$representation[indices] == "original"]
    if (!length(original_index)) next
    original_index <- original_index[1L]
    original_ok <- identical(results$parse_status[original_index], "ok")
    original_action <- results$parsed_action[original_index]
    for (i in indices) {
      if (results$representation[i] == "original") {
        results$mr_consistent[i] <- original_ok
        next
      }
      if (!original_ok || !identical(results$parse_status[i], "ok")) next
      expected <- if (identical(results$output_relation[i], "chips")) {
        scale_action_label(original_action, results$scale_factor[i])
      } else {
        original_action
      }
      results$mr_consistent[i] <- actions_equal(results$parsed_action[i], expected)
    }
  }
  results
}

write_pilot_results <- function(results, path) {
  write_csv_return(results, path)
}
