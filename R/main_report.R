main_model_ids <- function() {
  c("qwen25-3b", "gemma2-2b", "deepseek-flash", "kimi-for-coding", "k3.1-pro",
    "gpt-6-luna", "gpt-6-sol", "claude-haiku-5.5", "claude-sonnet-5.5", "deepseek-v4-pro")
}

main_model_specs <- function() {
  data.frame(
    model_id = main_model_ids(),
    matrix_source = c("native", "native", "native", "hosted", "hosted", "hosted", "hosted",
                      "hosted", "hosted", "deepseek_pro"),
    checkpoint = c(
      "data/derived/formal_native/checkpoint.jsonl",
      "data/derived/formal_native/checkpoint.jsonl",
      "data/derived/formal_native_deepseek/checkpoint.jsonl",
      file.path("data/derived/main_native", c("kimi-for-coding", "k3.1-pro", "gpt-6-luna",
                                               "gpt-6-sol", "claude-haiku-5.5", "claude-sonnet-5.5",
                                               "deepseek-v4-pro"), "checkpoint.jsonl")
    ),
    stringsAsFactors = FALSE
  )
}

main_model_matrix <- function(model_id, spec, matrices) {
  source <- spec$matrix_source
  matrix <- matrices[[source]]
  if (is.null(matrix)) stop("Unknown matrix source: ", source, call. = FALSE)
  rows <- matrix[matrix$model_id == model_id, , drop = FALSE]
  if (nrow(rows) != 3600L) stop(model_id, " has ", nrow(rows), " planned rows; expected 3600.", call. = FALSE)
  rows
}

load_main_results <- function(model_ids = main_model_ids()) {
  specs <- main_model_specs()
  specs <- specs[specs$model_id %in% model_ids, , drop = FALSE]
  if (!setequal(specs$model_id, model_ids)) stop("Unknown main model ids.", call. = FALSE)
  native <- read.csv("data/experiment/native_matrix.csv", stringsAsFactors = FALSE)
  hosted <- read.csv("data/experiment/main_native_hosted_matrix.csv", stringsAsFactors = FALSE)
  pro <- read.csv("data/experiment/main_native_deepseek_pro_matrix.csv", stringsAsFactors = FALSE)
  matrices <- list(native = native, hosted = hosted, deepseek_pro = pro)
  results <- list()
  audits <- list()
  for (i in seq_len(nrow(specs))) {
    spec <- specs[i, , drop = FALSE]
    model_id <- spec$model_id
    matrix <- main_model_matrix(model_id, spec, matrices)
    completed <- completed_request_ids(spec$checkpoint)
    missing <- setdiff(matrix$request_id, completed)
    audit <- data.frame(
      model_id = model_id, planned = nrow(matrix), completed = length(intersect(matrix$request_id, completed)),
      missing = length(missing), routing_mismatches = NA_integer_, generation_mismatches = NA_integer_,
      audit_method = if (spec$matrix_source == "native") "legacy-native-verified" else "live-checkpoint",
      stringsAsFactors = FALSE
    )
    if (length(missing)) {
      audit$routing_mismatches <- NA_integer_
      audits[[model_id]] <- audit
      stop(model_id, " has ", length(missing), " incomplete requests.", call. = FALSE)
    }
    details <- hosted_smoke_details(spec$checkpoint)
    details <- details[details$request_id %in% matrix$request_id, , drop = FALSE]
    if (spec$matrix_source %in% c("hosted", "deepseek_pro") || model_id == "deepseek-flash") {
      audit$routing_mismatches <- nrow(main_model_mismatches(details))
    }
    if (spec$matrix_source == "hosted") {
      audit$generation_mismatches <- sum(is.na(details$max_tokens) | details$max_tokens != 8192L)
      if (model_id %in% c("kimi-for-coding", "k3.1-pro")) {
        audit$generation_mismatches <- audit$generation_mismatches +
          sum(is.na(details$thinking_effort) | details$thinking_effort != "low")
      }
    }
    if (spec$matrix_source == "deepseek_pro") {
      audit$generation_mismatches <- sum(is.na(details$max_tokens) | details$max_tokens != 32L |
                                          is.na(details$thinking_type) | details$thinking_type != "disabled")
    }
    if (isTRUE(audit$routing_mismatches > 0L) || isTRUE(audit$generation_mismatches > 0L)) {
      audits[[model_id]] <- audit
      stop(model_id, " failed routing/generation audit.", call. = FALSE)
    }
    result <- checkpoint_to_pilot_results(spec$checkpoint, matrix)
    if (nrow(result) != 3600L || anyDuplicated(result$request_id)) {
      stop(model_id, " did not produce 3600 unique results.", call. = FALSE)
    }
    results[[model_id]] <- result
    audits[[model_id]] <- audit
  }
  combined <- do.call(rbind, results)
  rownames(combined) <- NULL
  list(results = add_main_reliability_metrics(combined),
       audit = do.call(rbind, audits), specs = specs)
}

bind_main_details <- function(chunks) {
  columns <- unique(unlist(lapply(chunks, names), use.names = FALSE))
  chunks <- lapply(chunks, function(chunk) {
    chunk[setdiff(columns, names(chunk))] <- NA
    chunk[columns]
  })
  details <- do.call(rbind, chunks)
  rownames(details) <- NULL
  details
}

collect_main_details <- function(model_ids = main_model_ids()) {
  specs <- main_model_specs()
  specs <- specs[specs$model_id %in% model_ids, , drop = FALSE]
  chunks <- lapply(seq_len(nrow(specs)), function(i) {
    details <- hosted_smoke_details(specs$checkpoint[i])
    details[details$model_id == specs$model_id[i], , drop = FALSE]
  })
  bind_main_details(chunks)
}

main_usage_with_deepseek_cost <- function(details, target_calls = 3600L) {
  usage <- main_usage_summary(details, target_calls = target_calls)
  usage$off_peak_usd <- NA_real_
  usage$peak_usd <- NA_real_
  for (i in seq_len(nrow(usage))) {
    model_id <- usage$model_id[i]
    rates <- switch(model_id,
      "deepseek-flash" = c(0.15, 0.003, 0.60, 0.30, 0.006, 1.20),
      "deepseek-v4-pro" = c(0.66, 0.022, 1.98, 1.32, 0.044, 3.96),
      NULL
    )
    if (!is.null(rates)) {
      cache_miss <- max(usage$prompt_tokens[i] - usage$cached_tokens[i], 0)
      usage$off_peak_usd[i] <- (cache_miss * rates[1L] + usage$cached_tokens[i] * rates[2L] +
                                  usage$completion_tokens[i] * rates[3L]) / 1e6
      usage$peak_usd[i] <- (cache_miss * rates[4L] + usage$cached_tokens[i] * rates[5L] +
                              usage$completion_tokens[i] * rates[6L]) / 1e6
    }
  }
  usage
}
