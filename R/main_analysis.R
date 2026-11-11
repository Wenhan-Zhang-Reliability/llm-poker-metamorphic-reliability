add_main_reliability_metrics <- function(results) {
  required <- c("state_id", "model_id", "representation", "repeat_index", "parse_status",
                "parsed_action", "label_agreement", "mr_consistent")
  missing <- setdiff(required, names(results))
  if (length(missing)) stop("Results are missing: ", paste(missing, collapse = ", "), call. = FALSE)
  results$mr_all_case <- NA
  transformed <- results$representation != "original"
  results$mr_all_case[transformed] <- as.numeric(!is.na(results$mr_consistent[transformed]) &
                                                   results$mr_consistent[transformed])
  results$label_agreement_conditional <- ifelse(results$parse_status == "ok",
                                                 as.numeric(results$label_agreement), NA_real_)
  results
}

main_repeat_agreement <- function(results) {
  results <- add_main_reliability_metrics(results)
  group_columns <- intersect(c("prompt_family", "state_id", "model_id", "representation",
                               "phase", "evaluation_at"), names(results))
  grouping <- c("prompt_family", "state_id", "model_id", "representation")
  grouping <- intersect(grouping, names(results))
  groups <- split(seq_len(nrow(results)), do.call(paste, c(results[grouping], sep = "\r")))
  chunks <- lapply(groups, function(indices) {
    rows <- results[indices, , drop = FALSE]
    repeats <- sort(unique(rows$repeat_index))
    if (!identical(as.integer(repeats), c(1L, 2L))) {
      stop("Each repeat pair must contain repeat_index 1 and 2.", call. = FALSE)
    }
    first <- rows[rows$repeat_index == 1L, , drop = FALSE]
    second <- rows[rows$repeat_index == 2L, , drop = FALSE]
    if (nrow(first) != 1L || nrow(second) != 1L) {
      stop("Each repeat pair must have exactly one row per repeat.", call. = FALSE)
    }
    valid <- first$parse_status == "ok" && second$parse_status == "ok"
    out <- first[1L, group_columns, drop = FALSE]
    out$action_r1 <- first$parsed_action
    out$action_r2 <- second$parsed_action
    out$repeat_all_case <- as.numeric(valid && actions_equal(first$parsed_action, second$parsed_action))
    out$repeat_conditional <- if (valid) {
      as.numeric(actions_equal(first$parsed_action, second$parsed_action))
    } else {
      NA_real_
    }
    out
  })
  combined <- do.call(rbind, chunks)
  rownames(combined) <- NULL
  combined
}

main_metric_summary <- function(results, group_vars = c("model_id", "representation")) {
  results <- add_main_reliability_metrics(results)
  groups <- split(seq_len(nrow(results)), do.call(paste, c(results[group_vars], sep = "\r")))
  chunks <- lapply(groups, function(indices) {
    x <- results[indices, , drop = FALSE]
    out <- x[1L, group_vars, drop = FALSE]
    out$n <- nrow(x)
    out$n_states <- length(unique(x$state_id))
    out$label_agreement <- mean(as.numeric(x$label_agreement), na.rm = TRUE)
    out$label_agreement_conditional <- mean(x$label_agreement_conditional, na.rm = TRUE)
    out$parse_failure_rate <- mean(x$parse_status != "ok")
    transformed <- x[x$representation != "original", , drop = FALSE]
    out$mr_all_case <- if (!nrow(transformed)) NA_real_ else mean(transformed$mr_all_case, na.rm = TRUE)
    out$mr_conditional <- if (!nrow(transformed)) {
      NA_real_
    } else {
      mean(as.numeric(transformed$mr_consistent), na.rm = TRUE)
    }
    out
  })
  combined <- do.call(rbind, chunks)
  rownames(combined) <- NULL
  combined
}

main_paired_data <- function(results, metric, model_a, model_b, representation = NULL) {
  results <- add_main_reliability_metrics(results)
  if (!metric %in% names(results)) stop("Unknown metric: ", metric, call. = FALSE)
  if (!is.null(representation)) results <- results[results$representation %in% representation, ]
  pair_columns <- c("state_id", "representation", "repeat_index")
  selected <- results[results$model_id %in% c(model_a, model_b),
                      c(pair_columns, "model_id", metric), drop = FALSE]
  key <- do.call(paste, c(selected[pair_columns], sep = "\r"))
  if (anyDuplicated(paste(key, selected$model_id, sep = "\r"))) {
    stop("Paired data must be unique by state, representation, repeat, and model.", call. = FALSE)
  }
  first <- selected[selected$model_id == model_a, , drop = FALSE]
  second <- selected[selected$model_id == model_b, , drop = FALSE]
  names(first)[names(first) == metric] <- "value_a"
  names(second)[names(second) == metric] <- "value_b"
  first$model_id <- NULL
  second$model_id <- NULL
  paired <- merge(first, second, by = pair_columns, all = FALSE)
  paired <- paired[is.finite(paired$value_a) & is.finite(paired$value_b), , drop = FALSE]
  if (!nrow(paired)) stop("No finite paired observations.", call. = FALSE)
  paired$delta <- paired$value_a - paired$value_b
  paired
}

paired_cluster_bootstrap <- function(results, metric, model_a, model_b, representation = NULL,
                                     n_boot = 2000L, seed = 20261026L, conf_level = 0.95,
                                     strata_var = NULL) {
  paired <- main_paired_data(results, metric, model_a, model_b, representation)
  states <- unique(paired$state_id)
  rows_by_state <- split(seq_len(nrow(paired)), paired$state_id)
  if (!is.null(strata_var)) {
    state_strata <- unique(results[c("state_id", strata_var)])
    if (anyDuplicated(state_strata$state_id)) stop("Bootstrap strata must be unique by state.", call. = FALSE)
    strata <- state_strata[[strata_var]][match(states, state_strata$state_id)]
  }
  strata_groups <- if (is.null(strata_var)) NULL else suppressWarnings(split(states, strata))
  set.seed(seed)
  boot <- numeric(n_boot)
  for (b in seq_len(n_boot)) {
    if (is.null(strata_var)) {
      draw <- states[sample.int(length(states), length(states), replace = TRUE)]
    } else {
      draw <- unlist(lapply(strata_groups, function(x) x[sample.int(length(x), length(x), replace = TRUE)]),
                       use.names = FALSE)
    }
    indices <- unlist(rows_by_state[draw], use.names = FALSE)
    boot[b] <- mean(paired$delta[indices])
  }
  alpha <- (1 - conf_level) / 2
  probability <- function(x) (sum(x) + 1) / (n_boot + 1)
  data.frame(
    model_a = model_a, model_b = model_b,
    representation = if (is.null(representation)) "pooled" else paste(representation, collapse = "+"),
    metric = metric, n_pairs = nrow(paired), n_states = length(states),
    estimate = mean(paired$delta), bootstrap_se = stats::sd(boot),
    ci_lower = unname(stats::quantile(boot, alpha)), ci_upper = unname(stats::quantile(boot, 1 - alpha)),
    p_value = min(1, 2 * min(probability(boot <= 0), probability(boot >= 0))),
    n_boot = n_boot, conf_level = conf_level, stringsAsFactors = FALSE
  )
}

main_family_contrasts <- function(results, metric = "mr_all_case", n_boot = 2000L,
                                  seed = 20261026L, strata_var = NULL) {
  pairs <- list(
    c("deepseek-flash", "deepseek-v4-pro"),
    c("kimi-for-coding", "k3.1-pro"),
    c("gpt-6-luna", "gpt-6-sol"),
    c("claude-haiku-5.5", "claude-sonnet-5.5")
  )
  chunks <- lapply(seq_along(pairs), function(i) {
    pair <- pairs[[i]]
    if (!all(pair %in% results$model_id)) return(NULL)
    paired_cluster_bootstrap(results, metric, pair[1L], pair[2L],
                             representation = c("suits", "chips"),
                             n_boot = n_boot, seed = seed + i - 1L, strata_var = strata_var)
  })
  contrasts <- do.call(rbind, chunks)
  if (is.null(contrasts)) return(data.frame())
  contrasts$p_holm <- stats::p.adjust(contrasts$p_value, method = "holm")
  rownames(contrasts) <- NULL
  contrasts
}
