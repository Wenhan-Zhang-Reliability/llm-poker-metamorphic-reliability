main_original_repeat_rows <- function(results) {
  original <- results[results$representation == "original", , drop = FALSE]
  grouping <- c("state_id", "model_id")
  groups <- split(seq_len(nrow(original)), do.call(paste, c(original[grouping], sep = "\r")), drop = TRUE)
  chunks <- lapply(groups, function(indices) {
    x <- original[indices, , drop = FALSE]
    if (nrow(x) != 2L || !setequal(x$repeat_index, c(1L, 2L))) {
      stop("Original repeat groups must contain exactly repeats 1 and 2.", call. = FALSE)
    }
    first <- x[x$repeat_index == 1L, , drop = FALSE]
    second <- x[x$repeat_index == 2L, , drop = FALSE]
    valid <- first$parse_status == "ok" && second$parse_status == "ok"
    out <- first[1L, c("state_id", "model_id", "phase", "evaluation_at"), drop = FALSE]
    out$repeat_all_case <- as.numeric(valid && actions_equal(first$parsed_action, second$parsed_action))
    out$repeat_conditional <- if (valid) as.numeric(actions_equal(first$parsed_action, second$parsed_action)) else NA_real_
    out
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_original_repeat_summary <- function(results) {
  rows <- main_original_repeat_rows(results)
  chunks <- lapply(split(rows, rows$model_id), function(x) {
    data.frame(
      model_id = x$model_id[1L], n_pairs = nrow(x),
      n_valid_pairs = sum(is.finite(x$repeat_conditional)),
      repeat_all_case = mean(x$repeat_all_case),
      repeat_conditional = mean(x$repeat_conditional, na.rm = TRUE),
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}

main_mr_repeat_baseline_rows <- function(results) {
  results <- add_main_reliability_metrics(results)
  transformed <- results[results$representation != "original", , drop = FALSE]
  repeats <- main_original_repeat_rows(results)
  keys <- c("state_id", "model_id")
  merged <- merge(transformed, repeats, by = keys, all.x = TRUE, suffixes = c("", "_repeat"))
  if (anyNA(merged$repeat_all_case)) stop("Every MR row needs an original repeat baseline.", call. = FALSE)
  merged$delta_all <- merged$mr_all_case - merged$repeat_all_case
  merged$delta_conditional <- merged$mr_consistent - merged$repeat_conditional
  merged
}

main_mr_repeat_contrasts <- function(results, metric = c("delta_all", "delta_conditional"),
                                     n_boot = 10000L, seed = 20261111L) {
  metric <- match.arg(metric)
  rows <- main_mr_repeat_baseline_rows(results)
  cluster_bootstrap_pilot(rows, n_boot = n_boot, seed = seed, metric = metric,
                          group_vars = "model_id", strata_var = "evaluation_at")
}

main_action_opportunity_rates <- function(results) {
  original <- results[results$representation == "original" & results$parse_status == "ok", , drop = FALSE]
  groups <- split(seq_len(nrow(original)), original$model_id)
  chunks <- lapply(groups, function(x) {
    x <- original[x, , drop = FALSE]
    is_bet_raise <- vapply(x$parsed_action, function(action) action_parts(action)$type %in% c("bet", "raise"), logical(1))
    has_opportunity <- vapply(x$available_moves, function(moves) {
      any(vapply(split_available_moves(moves), function(action) action_parts(action)$type %in% c("bet", "raise"), logical(1)))
    }, logical(1))
    data.frame(
      model_id = x$model_id[1L], n_valid = nrow(x), n_bet_raise_legal = sum(has_opportunity),
      n_bet_raise_chosen = sum(is_bet_raise & has_opportunity),
      bet_raise_rate_given_opportunity = if (sum(has_opportunity)) mean(is_bet_raise[has_opportunity]) else NA_real_,
      bet_raise_legal_rate = mean(has_opportunity), stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  rownames(out) <- NULL
  out
}
