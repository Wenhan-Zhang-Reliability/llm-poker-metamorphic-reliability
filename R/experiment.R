pilot_required_fields <- function() {
  c("request_id", "state_id", "model_id", "representation", "repeat_index",
    "prompt", "expected_label", "available_moves", "output_relation",
    "scale_factor", "suit_permutation")
}

validate_pilot_matrix <- function(pilot_matrix, expected_rows = NULL) {
  if (!is.data.frame(pilot_matrix)) stop("Pilot matrix must be a data frame.", call. = FALSE)
  missing <- setdiff(pilot_required_fields(), names(pilot_matrix))
  if (length(missing)) {
    stop("Pilot matrix is missing fields: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!is.null(expected_rows) && nrow(pilot_matrix) != as.integer(expected_rows)) {
    stop("Pilot matrix has ", nrow(pilot_matrix), " rows; expected ", as.integer(expected_rows), ".",
         call. = FALSE)
  }
  if (!nrow(pilot_matrix)) stop("Pilot matrix is empty.", call. = FALSE)
  if (anyNA(pilot_matrix$request_id) || any(!nzchar(pilot_matrix$request_id))) {
    stop("request_id must be non-empty.", call. = FALSE)
  }
  if (anyDuplicated(pilot_matrix$request_id)) stop("request_id must be unique.", call. = FALSE)
  if (anyNA(pilot_matrix$prompt) || any(!nzchar(pilot_matrix$prompt))) {
    stop("prompt must be non-empty.", call. = FALSE)
  }
  valid_representations <- c("original", "suits", "chips", "json", "pooled_mr",
                            "suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  if (any(!pilot_matrix$representation %in% valid_representations)) {
    stop("Unknown representation in pilot matrix.", call. = FALSE)
  }
  if (anyNA(pilot_matrix$repeat_index) || any(pilot_matrix$repeat_index < 1L)) {
    stop("repeat_index must be positive.", call. = FALSE)
  }
  if (!is.numeric(pilot_matrix$scale_factor) || any(!is.finite(pilot_matrix$scale_factor))) {
    stop("scale_factor must be finite numeric.", call. = FALSE)
  }
  invisible(TRUE)
}

write_pilot_matrix <- function(pilot_matrix, path) {
  validate_pilot_matrix(pilot_matrix)
  write_csv_return(pilot_matrix, path)
}

read_pilot_checkpoint <- function(path) {
  if (is.null(path) || !file.exists(path)) return(list())
  lines <- readLines(path, warn = FALSE, encoding = "UTF-8")
  lines <- lines[nzchar(trimws(lines))]
  lapply(seq_along(lines), function(i) {
    record <- tryCatch(
      jsonlite::fromJSON(lines[i], simplifyVector = FALSE),
      error = function(e) NULL
    )
    if (is.null(record) || !is.list(record)) {
      stop("Malformed checkpoint JSON on line ", i, " of ", path, call. = FALSE)
    }
    record
  })
}

checkpoint_record_completed <- function(record) {
  status <- record$status
  is.null(status) || identical(as.character(status)[1L], "completed")
}

completed_request_ids <- function(path) {
  records <- read_pilot_checkpoint(path)
  if (!length(records)) return(character())
  ids <- vapply(records, function(record) {
    if (is.null(record$request_id) || checkpoint_record_completed(record)) {
      if (is.null(record$request_id)) NA_character_ else as.character(record$request_id)[1L]
    } else {
      NA_character_
    }
  }, character(1))
  unique(ids[!is.na(ids)])
}

pilot_checkpoint_status <- function(request_ids, completed_ids = character()) {
  data.frame(
    request_id = as.character(request_ids),
    status = ifelse(as.character(request_ids) %in% as.character(completed_ids),
                    "completed", "pending"),
    stringsAsFactors = FALSE
  )
}

as_checkpoint_records <- function(records) {
  if (is.data.frame(records)) {
    return(lapply(seq_len(nrow(records)), function(i) {
      record <- as.list(records[i, , drop = FALSE])
      lapply(record, function(value) if (is.factor(value)) as.character(value) else value)
    }))
  }
  if (is.list(records) && !is.null(records$request_id)) return(list(records))
  if (is.list(records)) return(records)
  stop("Checkpoint records must be a data frame or list.", call. = FALSE)
}

append_pilot_checkpoint <- function(records, path) {
  records <- as_checkpoint_records(records)
  if (!length(records)) {
    return(list(appended = 0L, skipped = 0L, path = path))
  }
  ids <- vapply(records, function(record) {
    if (is.null(record$request_id) || length(record$request_id) != 1L ||
        is.na(record$request_id) || !nzchar(as.character(record$request_id))) {
      stop("Every checkpoint record needs one request_id.", call. = FALSE)
    }
    as.character(record$request_id)
  }, character(1))
  completed <- completed_request_ids(path)
  seen <- character()
  keep <- logical(length(records))
  for (i in seq_along(records)) {
    keep[i] <- !(ids[i] %in% completed || ids[i] %in% seen)
    seen <- c(seen, ids[i])
  }
  appended <- sum(keep)
  if (appended > 0L) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    lines <- vapply(records[keep], function(record) {
      jsonlite::toJSON(record, auto_unbox = TRUE, null = "null", na = "null", digits = NA)
    }, character(1))
    connection <- file(path, open = "ab")
    on.exit(close(connection), add = TRUE)
    writeLines(enc2utf8(lines), connection, sep = "\n", useBytes = TRUE)
  }
  list(appended = as.integer(appended), skipped = as.integer(length(records) - appended), path = path)
}

execute_pilot <- function(pilot_matrix, models = pilot_models(),
                          checkpoint_path = "data/derived/pilot/checkpoint.jsonl",
                          dry_run = TRUE, limit = NULL, resume = FALSE,
                          expected_rows = 6400L, root = ".") {
  validate_pilot_matrix(pilot_matrix, expected_rows)
  if (!is.null(limit)) {
    limit <- as.integer(limit)
    if (is.na(limit) || limit < 1L) stop("limit must be a positive integer.", call. = FALSE)
  }
  completed <- completed_request_ids(checkpoint_path)
  incomplete <- setdiff(pilot_matrix$request_id, completed)
  pending <- if (isTRUE(resume)) incomplete else pilot_matrix$request_id
  file_status <- model_file_status(models, root)
  used_models <- unique(pilot_matrix$model_id)
  file_status <- file_status[file_status$model_id %in% used_models, , drop = FALSE]
  missing_models <- c(file_status$model_id[!file_status$exists],
                      setdiff(used_models, file_status$model_id))
  if (length(missing_models)) {
    warning("Model file(s) missing: ", paste(missing_models, collapse = ", "), call. = FALSE)
  }
  if (!isTRUE(dry_run)) {
    stop("Real execution is not available: the llama.cpp server adapter has not been implemented yet. ",
         "Use dry_run = TRUE or --dry-run.", call. = FALSE)
  }
  n_planned <- if (is.null(limit)) length(pending) else min(length(pending), limit)
  list(
    status = "ok",
    dry_run = TRUE,
    n_requests = nrow(pilot_matrix),
    n_completed = length(intersect(pilot_matrix$request_id, completed)),
    n_pending = length(incomplete),
    n_planned = as.integer(n_planned),
    resume = isTRUE(resume),
    models = file_status,
    missing_models = missing_models,
    checkpoint_path = checkpoint_path,
    checkpoint_status = pilot_checkpoint_status(pilot_matrix$request_id, completed)
  )
}

write_request_matrix <- write_pilot_matrix
read_jsonl <- read_pilot_checkpoint
append_jsonl <- append_pilot_checkpoint
request_status <- pilot_checkpoint_status
