ist_sensitivity_models <- function() {
  c("qwen25-3b", "gemma2-2b", "deepseek-flash", "deepseek-v4-pro", "gpt-6-sol")
}

ist_deferred_models <- function() {
  c("deepseek-flash", "deepseek-v4-pro", "kimi-for-coding", "gpt-6-luna", "gpt-6-sol")
}

ist_sensitivity_ids <- function() {
  states <- readRDS("data/experiment/sensitivity_states.rds")
  vapply(states, function(state) as.character(state$id), character(1))
}

ist_occasion_metrics <- function(results, details, occasion, models = ist_sensitivity_models()) {
  chunks <- list()
  append_metric <- function(model, metric, representation, estimate, n, n_states, time = NULL) {
    chunks[[length(chunks) + 1L]] <<- data.frame(
      model_id = model, occasion = occasion, metric = metric, representation = representation,
      n = as.integer(n), n_states = as.integer(n_states), estimate = as.numeric(estimate),
      min_utc = if (is.null(time)) NA_character_ else time[1L],
      max_utc = if (is.null(time)) NA_character_ else time[2L],
      stringsAsFactors = FALSE
    )
  }
  for (model in models) {
    x <- results[results$model_id == model, , drop = FALSE]
    d <- details[details$model_id == model, , drop = FALSE]
    time <- c(min(d$timestamp_utc, na.rm = TRUE), max(d$timestamp_utc, na.rm = TRUE))
    repeats <- main_original_repeat_rows(x)
    append_metric(model, "orig_repeat", "original_repeat", mean(repeats$repeat_all_case),
                  nrow(repeats), length(unique(repeats$state_id)), time)
    failure <- main_mr_failure_rows(x)
    pooled <- failure[failure$representation != "action_order_rev", , drop = FALSE]
    append_metric(model, "mr_all_case", "pooled_suits_chips", mean(pooled$mr_all_case),
                  nrow(pooled), length(unique(pooled$state_id)), time)
    append_metric(model, "mr_consistent", "pooled_suits_chips", mean(pooled$mr_consistent, na.rm = TRUE),
                  sum(is.finite(pooled$mr_consistent)), length(unique(pooled$state_id)), time)
    for (representation in unique(failure$representation)) {
      f <- failure[failure$representation == representation, , drop = FALSE]
      append_metric(model, "mr_all_case", representation, mean(f$mr_all_case),
                    nrow(f), length(unique(f$state_id)), time)
      append_metric(model, "mr_consistent", representation, mean(f$mr_consistent, na.rm = TRUE),
                    sum(is.finite(f$mr_consistent)), length(unique(f$state_id)), time)
    }
    original <- x[x$representation == "original", , drop = FALSE]
    append_metric(model, "label_agreement", "original", mean(original$label_agreement),
                  nrow(original), length(unique(original$state_id)), time)
    append_metric(model, "label_agreement", "pooled", mean(x$label_agreement),
                  nrow(x), length(unique(x$state_id)), time)
    append_metric(model, "parse_failure", "original", mean(original$parse_status != "ok"),
                  nrow(original), length(unique(original$state_id)), time)
    append_metric(model, "parse_failure", "pooled", mean(x$parse_status != "ok"),
                  nrow(x), length(unique(x$state_id)), time)
    append_metric(model, "prompt_tokens_mean", "telemetry", mean(d$prompt_tokens, na.rm = TRUE),
                  nrow(d), length(unique(d$state_id)), time)
    append_metric(model, "reasoning_mean", "telemetry", mean(d$reasoning_tokens, na.rm = TRUE),
                  nrow(d), length(unique(d$state_id)), time)
    append_metric(model, "reasoning_median", "telemetry", stats::median(d$reasoning_tokens, na.rm = TRUE),
                  nrow(d), length(unique(d$state_id)), time)
    append_metric(model, "completion_mean", "telemetry", mean(d$completion_tokens, na.rm = TRUE),
                  nrow(d), length(unique(d$state_id)), time)
  }
  do.call(rbind, chunks)
}

ist_state_metrics <- function(results, model) {
  x <- results[results$model_id == model, , drop = FALSE]
  ids <- sort(unique(x$state_id))
  evaluation <- x$evaluation_at[match(ids, x$state_id)]
  repeats <- main_original_repeat_rows(x)
  failure <- main_mr_failure_rows(x)
  failure <- failure[failure$representation != "action_order_rev", , drop = FALSE]
  pooled_mean <- function(data, value, na_rm = FALSE) {
    vapply(ids, function(id) {
      z <- data[data$state_id == id, , drop = FALSE]
      if (na_rm && !any(is.finite(z[[value]]))) return(NA_real_)
      mean(z[[value]], na.rm = na_rm)
    }, numeric(1))
  }
  original <- x[x$representation == "original", , drop = FALSE]
  data.frame(
    state_id = ids, evaluation_at = evaluation,
    orig_repeat = repeats$repeat_all_case[match(ids, repeats$state_id)],
    mr_all_case = pooled_mean(failure, "mr_all_case"),
    mr_consistent = pooled_mean(failure, "mr_consistent", na_rm = TRUE),
    label_original = pooled_mean(original, "label_agreement"),
    label_pooled = pooled_mean(x, "label_agreement"),
    parse_original = vapply(ids, function(id) mean(original$parse_status[original$state_id == id] != "ok"), numeric(1)),
    parse_pooled = vapply(ids, function(id) mean(x$parse_status[x$state_id == id] != "ok"), numeric(1)),
    stringsAsFactors = FALSE
  )
}

ist_occasion_contrasts <- function(oct, dec, strict, n_boot = 10000L) {
  metrics <- c("orig_repeat", "mr_all_case", "mr_consistent", "label_original",
               "label_pooled", "parse_original", "parse_pooled")
  comparisons <- list(
    c("dec_blind_2b_minus_oct_blind", "dec", "oct"),
    c("strict_minus_dec_blind_2b", "strict", "dec"),
    c("strict_minus_oct_blind", "strict", "oct")
  )
  chunks <- list()
  for (model in ist_sensitivity_models()) {
    state_data <- list(
      oct = ist_state_metrics(oct, model),
      dec = ist_state_metrics(dec, model),
      strict = ist_state_metrics(strict, model)
    )
    for (comparison in comparisons) {
      a <- state_data[[comparison[2L]]]
      b <- state_data[[comparison[3L]]]
      stopifnot(identical(a$state_id, b$state_id), nrow(a) == 120L)
      for (metric in metrics) {
        effect <- revision_interval(a[[metric]], b[[metric]], a$state_id, a$evaluation_at,
                                    n_boot = n_boot, seed = 20261221L + length(chunks),
                                    mode = if (metric == "mr_consistent") "common" else "all", m = 5L)
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, comparison = comparison[1L], metric = metric,
          n_states = nrow(a), n_common = sum(is.finite(a[[metric]]) & is.finite(b[[metric]])),
          estimate = effect["estimate"], ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
          sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
          bootstrap_se = effect["bootstrap_se"], p_value = effect["p_value"],
          n_boot = n_boot, stringsAsFactors = FALSE
        )
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$comparison, out$metric,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}

ist_deferred_telemetry <- function(main, strict, details) {
  metrics <- c("prompt_tokens_mean", "prompt_tokens_median", "cached_tokens_mean", "cached_tokens_median",
               "reasoning_mean", "reasoning_median", "completion_mean", "completion_median",
               "orig_repeat", "mr_all_case", "label_agreement")
  chunks <- list()
  for (model in ist_deferred_models()) {
    oct <- main[main$model_id == model, , drop = FALSE]
    dec <- strict[strict$model_id == model, , drop = FALSE]
    od <- details[details$model_id == model & details$condition == "blind-native", , drop = FALSE]
    dd <- details[details$model_id == model & details$condition == "strict-output", , drop = FALSE]
    oct_repeat <- main_original_repeat_rows(oct)
    dec_repeat <- main_original_repeat_rows(dec)
    oct_failure <- main_mr_failure_rows(oct)
    dec_failure <- main_mr_failure_rows(dec)
    oct_values <- c(
      mean(od$prompt_tokens, na.rm = TRUE), stats::median(od$prompt_tokens, na.rm = TRUE),
      mean(od$cached_tokens, na.rm = TRUE), stats::median(od$cached_tokens, na.rm = TRUE),
      mean(od$reasoning_tokens, na.rm = TRUE), stats::median(od$reasoning_tokens, na.rm = TRUE),
      mean(od$completion_tokens, na.rm = TRUE), stats::median(od$completion_tokens, na.rm = TRUE),
      mean(oct_repeat$repeat_all_case), mean(oct_failure$mr_all_case), mean(oct$label_agreement)
    )
    dec_values <- c(
      mean(dd$prompt_tokens, na.rm = TRUE), stats::median(dd$prompt_tokens, na.rm = TRUE),
      mean(dd$cached_tokens, na.rm = TRUE), stats::median(dd$cached_tokens, na.rm = TRUE),
      mean(dd$reasoning_tokens, na.rm = TRUE), stats::median(dd$reasoning_tokens, na.rm = TRUE),
      mean(dd$completion_tokens, na.rm = TRUE), stats::median(dd$completion_tokens, na.rm = TRUE),
      mean(dec_repeat$repeat_all_case), mean(dec_failure$mr_all_case), mean(dec$label_agreement)
    )
    for (i in seq_along(metrics)) {
      chunks[[length(chunks) + 1L]] <- data.frame(
        model_id = model, metric = metrics[i], oct_blind = oct_values[i], dec_strict = dec_values[i],
        difference = dec_values[i] - oct_values[i], oct_n = nrow(oct), dec_n = nrow(dec),
        n_states = 600L, oct_min_utc = min(od$timestamp_utc, na.rm = TRUE),
        oct_max_utc = max(od$timestamp_utc, na.rm = TRUE),
        dec_min_utc = min(dd$timestamp_utc, na.rm = TRUE),
        dec_max_utc = max(dd$timestamp_utc, na.rm = TRUE), stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, chunks)
}

ist_build_corpus_summary <- function() {
  config <- read.csv("data/derived/revision/system_config_summary.csv", stringsAsFactors = FALSE)
  window <- function(condition) {
    x <- config[config$condition == condition, ]
    c(min(x$min_utc), max(x$max_utc))
  }
  interface <- bind_main_details(lapply(c(
    "data/derived/formal/checkpoint.jsonl", "data/derived/formal_deepseek/checkpoint.jsonl",
    "data/derived/formal_native/checkpoint.jsonl", "data/derived/formal_native_deepseek/checkpoint.jsonl"
  ), revision_details_one, condition = "interface"))
  sensitivity <- bind_main_details(lapply(ist_sensitivity_models(), function(model) {
    revision_details_one(file.path("data/derived/revision/sensitivity", model, "checkpoint.jsonl"),
                         "dec_blind_native_2b")
  }))
  primary_window <- window("blind-native")
  hint_window <- window("invariance-hint")
  strict_window <- window("strict-output")
  out <- data.frame(
    suite = c("primary_blind_native", "invariance_hint", "strict_output", "interface_serialization", "multi_transform_sensitivity"),
    decisions = c(36000L, 36000L, 36000L, 42000L, 7200L),
    states = c(600L, 600L, 600L, 600L, 120L), models = c(10L, 10L, 10L, 5L, 5L),
    representations = c(3L, 3L, 3L, NA_integer_, 6L), repeats = c(2L, 2L, 2L, 2L, 2L),
    min_utc = c(primary_window[1L], hint_window[1L], strict_window[1L],
                min(interface$timestamp_utc, na.rm = TRUE), min(sensitivity$timestamp_utc, na.rm = TRUE)),
    max_utc = c(primary_window[2L], hint_window[2L], strict_window[2L],
                max(interface$timestamp_utc, na.rm = TRUE), max(sensitivity$timestamp_utc, na.rm = TRUE)),
    purpose = c("Construct separation and failure mechanisms", "Declarative invariance intervention",
                "Strict output contract intervention", "Compact, JSON, and native interface comparisons",
                "State-interleaved multi-transformation coverage"), stringsAsFactors = FALSE
  )
  stopifnot(sum(out$decisions) == 157200L)
  revision_write(out, "ist_corpus_summary.csv")
  out
}

ist_update_manifest <- function() {
  files <- list.files("data/derived/revision", pattern = "[.]csv$", full.names = FALSE,
                      recursive = TRUE)
  files <- setdiff(files, "manifest.csv")
  manifest <- data.frame(
    file = files,
    rows = vapply(files, function(path) nrow(read.csv(file.path("data/derived/revision", path))), integer(1)),
    sha256 = vapply(files, function(path) {
      digest::digest(file.path("data/derived/revision", path), algo = "sha256", file = TRUE)
    }, character(1)), stringsAsFactors = FALSE
  )
  revision_write(manifest, "manifest.csv")
  invisible(manifest)
}

ist_build_cross_occasion <- function(n_boot = 10000L) {
  ids <- ist_sensitivity_ids()
  stopifnot(length(ids) == 120L, !anyDuplicated(ids))
  main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
  dec <- read.csv("data/derived/revision/sensitivity/results.csv", stringsAsFactors = FALSE)
  strict <- read.csv("data/derived/ablation/strict-output/results.csv", stringsAsFactors = FALSE)
  main <- main[main$state_id %in% ids & main$model_id %in% ist_sensitivity_models(), , drop = FALSE]
  dec <- dec[dec$state_id %in% ids & dec$model_id %in% ist_sensitivity_models(), , drop = FALSE]
  strict <- strict[strict$state_id %in% ids & strict$model_id %in% ist_sensitivity_models(), , drop = FALSE]
  stopifnot(nrow(main) == 3600L, nrow(dec) == 7200L, nrow(strict) == 3600L)
  details <- revision_checkpoint_details()
  oct_details <- details[details$condition == "blind-native" & details$state_id %in% ids &
                           details$model_id %in% ist_sensitivity_models(), , drop = FALSE]
  strict_details <- details[details$condition == "strict-output" & details$state_id %in% ids &
                              details$model_id %in% ist_sensitivity_models(), , drop = FALSE]
  dec_details <- bind_main_details(lapply(ist_sensitivity_models(), function(model) {
    revision_details_one(file.path("data/derived/revision/sensitivity", model, "checkpoint.jsonl"),
                         "dec_blind_native_2b")
  }))
  triangulation <- rbind(
    ist_occasion_metrics(main, oct_details, "oct_blind_native"),
    ist_occasion_metrics(dec, dec_details, "dec_blind_native_2b"),
    ist_occasion_metrics(strict, strict_details, "strict_output")
  )
  contrasts <- ist_occasion_contrasts(main, dec, strict, n_boot = n_boot)
  full_main <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
  full_strict <- read.csv("data/derived/ablation/strict-output/results.csv", stringsAsFactors = FALSE)
  telemetry <- ist_deferred_telemetry(full_main, full_strict, details)
  revision_write(triangulation, "cross_occasion_drift_triangulation.csv")
  revision_write(contrasts, "cross_occasion_drift_contrasts.csv")
  revision_write(telemetry, "deferred_cohort_telemetry_drift.csv")
  ist_update_manifest()
  invisible(list(triangulation = triangulation, contrasts = contrasts, telemetry = telemetry))
}
