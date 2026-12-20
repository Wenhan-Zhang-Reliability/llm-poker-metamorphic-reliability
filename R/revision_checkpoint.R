revision_details_one <- function(path, condition) {
  records <- read_pilot_checkpoint(path)
  if (length(records)) {
    ids <- vapply(records, function(record) as.character(record$request_id), character(1))
    records <- records[!duplicated(ids, fromLast = TRUE)]
  }
  details <- hosted_smoke_details(path, records = records)
  if (!nrow(details) && !length(records)) {
    return(data.frame(
      request_id = character(), model_id = character(), state_id = character(),
      representation = character(), repeat_index = integer(), status = character(),
      http_status = numeric(), latency_ms = numeric(), parse_status = character(),
      response_text = character(), finish_reason = character(), actual_model = character(),
      resolved_model = character(), provider = character(), max_tokens = numeric(),
      thinking_type = character(), thinking_effort = character(), temperature = numeric(),
      prompt_tokens = numeric(), completion_tokens = numeric(), reasoning_tokens = numeric(),
      cached_tokens = numeric(), cost = numeric(), error = character(),
      timestamp_utc = character(), condition = character(), checkpoint = character(),
      stringsAsFactors = FALSE
    ))
  }
  if (nrow(details) != length(records)) stop("Checkpoint detail alignment failed: ", path, call. = FALSE)
  details$timestamp_utc <- vapply(records, function(record) {
    if (is.null(record$timestamp_utc)) NA_character_ else as.character(record$timestamp_utc)[1L]
  }, character(1))
  details$repeat_index <- vapply(records, function(record) {
    if (is.null(record$request$repeat_index)) NA_integer_ else as.integer(record$request$repeat_index)[1L]
  }, integer(1))
  details$condition <- condition
  details$checkpoint <- path
  details
}

revision_checkpoint_details <- function() {
  chunks <- list()
  specs <- main_model_specs()
  for (i in seq_len(nrow(specs))) {
    detail <- revision_details_one(specs$checkpoint[i], "blind-native")
    chunks[[length(chunks) + 1L]] <- detail[detail$model_id == specs$model_id[i], , drop = FALSE]
  }
  for (condition in prompt_ablation_conditions()) {
    for (model in prompt_ablation_models(condition)) {
      path <- file.path("data/derived/ablation", condition, model, "checkpoint.jsonl")
      chunks[[length(chunks) + 1L]] <- revision_details_one(path, condition)
    }
  }
  bind_main_details(chunks)
}

revision_config_text <- function(model) {
  if (model %in% c("qwen25-3b", "gemma2-2b")) {
    return("llama.cpp; Q4_K_M; temperature=0.1; top_p=0.95; max_tokens=32")
  }
  if (model %in% c("deepseek-flash", "deepseek-v4-pro")) {
    return("DeepSeek official; temperature=0.1; thinking=disabled; max_tokens=32")
  }
  if (model %in% c("kimi-for-coding", "k3.1-pro")) {
    return("Kimi Code official; max_tokens=8192; thinking=low")
  }
  "Open Design AMR; max_tokens=8192; provider-default sampling"
}

revision_provider_text <- function(model) {
  if (model %in% c("qwen25-3b", "gemma2-2b")) return("local llama.cpp")
  if (model %in% c("deepseek-flash", "deepseek-v4-pro")) return("DeepSeek official API")
  if (model %in% c("kimi-for-coding", "k3.1-pro")) return("Kimi Code official API")
  "Open Design AMR"
}

revision_system_config <- function(details) {
  chunks <- lapply(split(details, list(details$model_id, details$condition), drop = TRUE), function(x) {
    completion <- revision_quantiles(x$completion_tokens)
    reasoning <- revision_quantiles(x$reasoning_tokens)
    actual <- unique(na.omit(x$actual_model[x$actual_model != ""]))
    resolved <- unique(na.omit(x$resolved_model[x$resolved_model != ""]))
    provider <- unique(na.omit(x$provider[x$provider != ""]))
    data.frame(
      model_id = x$model_id[1L], condition = x$condition[1L],
      provider = revision_provider_text(x$model_id[1L]),
      actual_model = paste(actual, collapse = " | "),
      resolved_model = paste(resolved, collapse = " | "),
      routing_provider = paste(provider, collapse = " | "),
      generation_config = revision_config_text(x$model_id[1L]),
      n = nrow(x),
      completion_mean = completion["mean"], completion_median = completion["median"],
      completion_iqr = completion["iqr"], completion_max = completion["max"],
      reasoning_mean = reasoning["mean"], reasoning_median = reasoning["median"],
      reasoning_iqr = reasoning["iqr"], reasoning_max = reasoning["max"],
      n_truncated = sum(!is.na(x$finish_reason) & x$finish_reason == "length"),
      n_empty = sum(is.na(x$response_text) | !nzchar(x$response_text)),
      min_utc = min(x$timestamp_utc, na.rm = TRUE), max_utc = max(x$timestamp_utc, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

revision_attach_metrics <- function(details, results) {
  keep <- c("request_id", "mr_all_case", "mr_consistent", "label_agreement", "label_agreement_conditional")
  merge(details, results[keep], by = "request_id", all.x = TRUE, sort = FALSE)
}

revision_drift_audit <- function(details, results) {
  data <- revision_attach_metrics(details, results)
  calibration_ids <- revision_calibration_ids()
  chunks <- list()
  for (condition in unique(data$condition)) {
    for (model in unique(data$model_id[data$condition == condition])) {
      x <- data[data$condition == condition & data$model_id == model, , drop = FALSE]
      x$is_cal <- x$state_id %in% calibration_ids
      noncal <- x[!x$is_cal, , drop = FALSE]
      midpoint <- stats::median(as.POSIXct(noncal$timestamp_utc, tz = "UTC"), na.rm = TRUE)
      x$subset <- ifelse(x$is_cal, "cal_60", "noncal_540")
      early <- noncal[as.POSIXct(noncal$timestamp_utc, tz = "UTC") <= midpoint, , drop = FALSE]
      late <- noncal[as.POSIXct(noncal$timestamp_utc, tz = "UTC") > midpoint, , drop = FALSE]
      early$subset <- "noncal_early"
      late$subset <- "noncal_late"
      cal_60 <- x[x$is_cal, , drop = FALSE]
      cal_60$subset <- "cal_60"
      noncal_540 <- noncal
      noncal_540$subset <- "noncal_540"
      pieces <- list(cal_60, noncal_540, early, late)
      for (piece in pieces) {
        completion <- revision_quantiles(piece$completion_tokens)
        reasoning <- revision_quantiles(piece$reasoning_tokens)
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, condition = condition, subset = piece$subset[1L], n = nrow(piece),
          n_states = length(unique(piece$state_id)),
          min_utc = min(piece$timestamp_utc, na.rm = TRUE), max_utc = max(piece$timestamp_utc, na.rm = TRUE),
          reasoning_mean = reasoning["mean"], reasoning_median = reasoning["median"],
          completion_mean = completion["mean"], completion_median = completion["median"],
          parse_failure_rate = mean(piece$parse_status != "ok"),
          mr_all_case = mean(piece$mr_all_case, na.rm = TRUE), stringsAsFactors = FALSE
        )
      }
    }
  }
  do.call(rbind, chunks)
}

revision_deepseek_heterogeneity <- function(results) {
  baseline <- results[results$model_id == "deepseek-v4-pro" & results$condition == "blind-native", , drop = FALSE]
  hint <- results[results$model_id == "deepseek-v4-pro" & results$condition == "invariance-hint", , drop = FALSE]
  keys <- c("state_id", "representation", "repeat_index")
  paired <- merge(
    baseline[c(keys, "expected_label", "evaluation_at", "label_agreement")],
    hint[c(keys, "label_agreement")], by = keys, suffixes = c("_baseline", "_hint"))
  paired$is_cal <- paired$state_id %in% revision_calibration_ids()
  paired$label_class <- mechanism_action_class(paired$expected_label)
  chunks <- lapply(split(paired, list(paired$evaluation_at, paired$label_class, paired$is_cal), drop = TRUE), function(x) {
    data.frame(
      evaluation_at = x$evaluation_at[1L], label_class = x$label_class[1L], is_cal = x$is_cal[1L],
      n = nrow(x), baseline_label = mean(x$label_agreement_baseline),
      hint_label = mean(x$label_agreement_hint),
      label_gain = mean(x$label_agreement_hint - x$label_agreement_baseline), stringsAsFactors = FALSE
    )
  })
  do.call(rbind, chunks)
}

revision_deepseek_transitions <- function(results) {
  baseline <- results[results$model_id == "deepseek-v4-pro" & results$condition == "blind-native" &
                      results$representation == "original", , drop = FALSE]
  hint <- results[results$model_id == "deepseek-v4-pro" & results$condition == "invariance-hint" &
                  results$representation == "original", , drop = FALSE]
  keys <- c("state_id", "repeat_index")
  paired <- merge(
    baseline[c(keys, "parsed_action", "parse_status")],
    hint[c(keys, "parsed_action", "parse_status")], by = keys,
    suffixes = c("_baseline", "_hint"))
  paired <- paired[paired$parse_status_baseline == "ok" & paired$parse_status_hint == "ok", , drop = FALSE]
  paired$baseline_class <- mechanism_action_class(paired$parsed_action_baseline)
  paired$hint_class <- mechanism_action_class(paired$parsed_action_hint)
  out <- as.data.frame(table(paired$baseline_class, paired$hint_class), stringsAsFactors = FALSE)
  names(out) <- c("baseline_class", "hint_class", "n")
  total <- stats::aggregate(n ~ baseline_class, out, sum)
  out$proportion <- out$n / total$n[match(out$baseline_class, total$baseline_class)]
  out
}

revision_error_type <- function(x) {
  ifelse(is.na(x$response_text) | !nzchar(x$response_text), "empty",
         ifelse(!is.na(x$finish_reason) & x$finish_reason == "length", "length",
                ifelse(x$parse_status == "ambiguous", "ambiguous",
                       ifelse(x$parse_status == "ok", "ok", "no_match"))))
}

revision_prompt_mechanisms <- function(details) {
  data <- details
  data$response_text[is.na(data$response_text)] <- ""
  data$error_type <- revision_error_type(data)
  data$n_chars <- nchar(data$response_text, keepNA = FALSE)
  chunks <- lapply(split(data, list(data$model_id, data$condition, data$error_type), drop = TRUE), function(x) {
    completion <- revision_quantiles(x$completion_tokens)
    reasoning <- revision_quantiles(x$reasoning_tokens)
    data.frame(
      record_type = "token_summary", model_id = x$model_id[1L], condition = x$condition[1L],
      error_type = x$error_type[1L], n = nrow(x),
      chars_mean = mean(x$n_chars), chars_median = stats::median(x$n_chars),
      completion_mean = completion["mean"], completion_median = completion["median"],
      reasoning_mean = reasoning["mean"], reasoning_median = reasoning["median"],
      pattern = NA_character_, examples = NA_character_, stringsAsFactors = FALSE
    )
  })
  summaries <- do.call(rbind, chunks)
  patterns <- revision_failure_patterns(data)
  rbind(summaries, patterns)
}

revision_failure_patterns <- function(details) {
  baseline <- details[details$condition == "blind-native", , drop = FALSE]
  hint <- details[details$condition == "invariance-hint" &
                  details$model_id %in% c("claude-sonnet-5.5", "qwen25-3b"), , drop = FALSE]
  keys <- c("state_id", "representation", "repeat_index")
  paired <- merge(
    baseline[c(keys, "model_id", "parse_status")],
    hint[c(keys, "model_id", "parse_status", "response_text", "error_type")],
    by = c(keys, "model_id"), suffixes = c("_baseline", "_hint"))
  paired <- paired[paired$parse_status_baseline == "ok" & paired$parse_status_hint != "ok", , drop = FALSE]
  paired$response_text[is.na(paired$response_text)] <- ""
  paired$pattern <- paired$error_type
  chunks <- lapply(split(paired, list(paired$model_id, paired$pattern), drop = TRUE), function(x) {
    examples <- unique(x$response_text)
    examples <- examples[nzchar(examples)]
    examples <- substr(examples, 1L, 240L)
    data.frame(
      record_type = "new_failure_pattern", model_id = x$model_id[1L],
      condition = "invariance-hint", error_type = x$error_type[1L], n = nrow(x),
      chars_mean = mean(nchar(x$response_text, keepNA = FALSE)),
      chars_median = stats::median(nchar(x$response_text, keepNA = FALSE)),
      completion_mean = NA_real_, completion_median = NA_real_, reasoning_mean = NA_real_,
      reasoning_median = NA_real_, pattern = x$pattern[1L],
      examples = paste(utils::head(examples, 3L), collapse = " ||| "), stringsAsFactors = FALSE
    )
  })
  base <- do.call(rbind, chunks)
  explanation <- paired[nchar(paired$response_text, keepNA = FALSE) > 80L, , drop = FALSE]
  if (!nrow(explanation)) return(base)
  extra <- lapply(split(explanation, explanation$model_id), function(x) {
    examples <- substr(unique(x$response_text), 1L, 240L)
    data.frame(
      record_type = "new_failure_pattern", model_id = x$model_id[1L],
      condition = "invariance-hint", error_type = "explanation_text", n = nrow(x),
      chars_mean = mean(nchar(x$response_text, keepNA = FALSE)),
      chars_median = stats::median(nchar(x$response_text, keepNA = FALSE)),
      completion_mean = NA_real_, completion_median = NA_real_, reasoning_mean = NA_real_,
      reasoning_median = NA_real_, pattern = "explanation_text",
      examples = paste(utils::head(examples, 3L), collapse = " ||| "), stringsAsFactors = FALSE
    )
  })
  rbind(base, do.call(rbind, extra))
}
