revision_distribution <- function(a, b, states, strata, n_boot = 10000L,
                                 seed = 20261220L, mode = c("all", "common", "marginal")) {
  mode <- match.arg(mode)
  a <- as.numeric(a)
  b <- as.numeric(b)
  if (mode == "common") {
    keep <- is.finite(a) & is.finite(b)
    a <- a[keep]
    b <- b[keep]
    states <- states[keep]
    strata <- strata[keep]
  }
  states <- as.character(states)
  state_levels <- unique(states)
  strata_by_state <- tapply(as.character(strata), states, function(x) unique(x)[1L])
  if (anyNA(strata_by_state)) stop("Bootstrap strata must be unique by state.", call. = FALSE)
  groups <- suppressWarnings(split(state_levels, strata_by_state[state_levels]))
  rows_by_state <- split(seq_along(states), states)
  estimate <- if (mode == "marginal") mean(a, na.rm = TRUE) - mean(b, na.rm = TRUE) else mean(a - b)
  set.seed(as.integer(seed))
  boot <- numeric(n_boot)
  for (i in seq_len(n_boot)) {
    draw <- unlist(lapply(groups, function(x) x[sample.int(length(x), length(x), replace = TRUE)]),
                   use.names = FALSE)
    indices <- unlist(rows_by_state[draw], use.names = FALSE)
    boot[i] <- if (mode == "marginal") {
      mean(a[indices], na.rm = TRUE) - mean(b[indices], na.rm = TRUE)
    } else {
      mean(a[indices] - b[indices])
    }
  }
  list(estimate = estimate, boot = boot)
}

revision_interval <- function(a, b, states, strata, n_boot = 10000L,
                              seed = 20261220L, mode = "all", m = 1L) {
  if (!length(a) || !length(b) || !length(states)) {
    return(c(estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_,
             sidak_lower = NA_real_, sidak_upper = NA_real_, bootstrap_se = NA_real_, p_value = NA_real_))
  }
  if (mode == "common" && !any(is.finite(a) & is.finite(b))) {
    return(c(estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_,
             sidak_lower = NA_real_, sidak_upper = NA_real_, bootstrap_se = NA_real_, p_value = NA_real_))
  }
  fitted <- revision_distribution(a, b, states, strata, n_boot = n_boot, seed = seed, mode = mode)
  boot <- fitted$boot
  probability <- function(x) (sum(x) + 1) / (n_boot + 1L)
  alpha_sidak <- 1 - (1 - 0.05)^(1 / m)
  c(estimate = fitted$estimate,
    ci_lower = unname(stats::quantile(boot, 0.025)),
    ci_upper = unname(stats::quantile(boot, 0.975)),
    sidak_lower = unname(stats::quantile(boot, alpha_sidak / 2)),
    sidak_upper = unname(stats::quantile(boot, 1 - alpha_sidak / 2)),
    bootstrap_se = stats::sd(boot),
    p_value = min(1, 2 * min(probability(boot <= 0), probability(boot >= 0))))
}

revision_overlap <- function(results, n_boot = 10000L) {
  rows <- main_mr_repeat_baseline_rows(results)
  chunks <- lapply(main_model_ids(), function(model) {
    x <- rows[rows$model_id == model, , drop = FALSE]
    all_case <- revision_interval(x$mr_all_case, x$repeat_all_case, x$state_id,
                                  x$evaluation_at, n_boot = n_boot,
                                  seed = 20261220L + which(main_model_ids() == model), mode = "all")
    valid <- !is.na(x$mr_consistent) & !is.na(x$repeat_conditional)
    common <- x[valid, , drop = FALSE]
    conditional <- revision_interval(common$mr_consistent, common$repeat_conditional,
                                     common$state_id, common$evaluation_at, n_boot = n_boot,
                                     seed = 20261320L + which(main_model_ids() == model), mode = "common")
    data.frame(
      model_id = model,
      n_original_repeat_valid = length(unique(x$state_id[!is.na(x$repeat_conditional)])),
      n_mr_valid = sum(!is.na(x$mr_consistent)),
      n_common_states = length(unique(common$state_id)), n_common_valid_pairs = nrow(common),
      all_estimate = all_case["estimate"], all_ci_lower = all_case["ci_lower"],
      all_ci_upper = all_case["ci_upper"], all_p_value = all_case["p_value"],
      conditional_estimate = conditional["estimate"], conditional_ci_lower = conditional["ci_lower"],
      conditional_ci_upper = conditional["ci_upper"], conditional_p_value = conditional["p_value"],
      stringsAsFactors = FALSE
    )
  })
  out <- do.call(rbind, chunks)
  out$all_p_holm <- stats::p.adjust(out$all_p_value, "holm")
  out$conditional_p_holm <- stats::p.adjust(out$conditional_p_value, "holm")
  out
}

revision_intervention_quadrants <- function(results, condition, n_boot = 10000L) {
  baseline <- main_mr_failure_rows(results[results$condition == "blind-native", , drop = FALSE])
  treatment <- main_mr_failure_rows(results[results$condition == condition, , drop = FALSE])
  models <- unique(treatment$model_id)
  chunks <- list()
  for (model in models) {
    keys <- c("state_id", "representation", "repeat_index")
    a <- baseline[baseline$model_id == model,
                  c(keys, "parse_status", "mr_consistent", "evaluation_at", "protocol_failure")]
    b <- treatment[treatment$model_id == model,
                   c(keys, "parse_status", "mr_consistent", "protocol_failure")]
    paired <- merge(a, b, by = keys, suffixes = c("_baseline", "_treatment"))
    a_valid <- paired$protocol_failure_baseline == 0L
    b_valid <- paired$protocol_failure_treatment == 0L
    quadrant <- ifelse(a_valid & b_valid, "both_valid",
                       ifelse(!a_valid & b_valid, "rescued_by_treatment",
                              ifelse(a_valid & !b_valid, "lost_by_treatment", "neither_valid")))
    both <- paired[quadrant == "both_valid", , drop = FALSE]
    effect <- revision_interval(both$mr_consistent_treatment, both$mr_consistent_baseline,
                                both$state_id, both$evaluation_at, n_boot = n_boot,
                                seed = 20261220L + which(models == model), mode = "common")
    for (q in c("both_valid", "rescued_by_treatment", "lost_by_treatment", "neither_valid")) {
      x <- paired[quadrant == q, , drop = FALSE]
      chunks[[length(chunks) + 1L]] <- data.frame(
        condition = condition, model_id = model, quadrant = q, n = nrow(x),
        proportion = nrow(x) / nrow(paired),
        baseline_conditional_mr = if (q %in% c("both_valid", "lost_by_treatment")) mean(x$mr_consistent_baseline, na.rm = TRUE) else NA_real_,
        treatment_conditional_mr = if (q %in% c("both_valid", "rescued_by_treatment")) mean(x$mr_consistent_treatment, na.rm = TRUE) else NA_real_,
        conditional_mr = if (q == "both_valid") effect["estimate"] else NA_real_,
        ci_lower = if (q == "both_valid") effect["ci_lower"] else NA_real_,
        ci_upper = if (q == "both_valid") effect["ci_upper"] else NA_real_,
        p_value = if (q == "both_valid") effect["p_value"] else NA_real_,
        stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, chunks)
}

revision_family_data <- function(results, model_a, model_b, metric) {
  if (metric %in% c("mr_all_case", "mr_consistent")) {
    results <- results[results$representation != "original", , drop = FALSE]
  }
  keys <- c("state_id", "representation", "repeat_index")
  a <- results[results$model_id == model_a, c(keys, "evaluation_at", metric)]
  b <- results[results$model_id == model_b, c(keys, metric)]
  names(a)[names(a) == metric] <- "a"
  names(b)[names(b) == metric] <- "b"
  merge(a, b, by = keys)
}

revision_family_contrasts <- function(results, n_boot = 10000L) {
  pairs <- list(c("deepseek-flash", "deepseek-v4-pro"),
                c("kimi-for-coding", "k3.1-pro"),
                c("gpt-6-luna", "gpt-6-sol"),
                c("claude-haiku-5.5", "claude-sonnet-5.5"))
  chunks <- list()
  for (pair in pairs) {
    for (metric in c("mr_all_case", "mr_consistent", "label_agreement")) {
      for (mode in if (metric == "mr_consistent") c("common", "marginal") else "all") {
        data <- revision_family_data(results, pair[1L], pair[2L], metric)
        effect <- revision_interval(data$a, data$b, data$state_id, data$evaluation_at,
                                    n_boot = n_boot, seed = 20261220L + length(chunks),
                                    mode = mode, m = length(pairs))
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_a = pair[1L], model_b = pair[2L], metric = metric, mode = mode,
          n_pairs = if (mode == "common") sum(is.finite(data$a) & is.finite(data$b)) else nrow(data), estimate = effect["estimate"], ci_lower = effect["ci_lower"],
          ci_upper = effect["ci_upper"], sidak_lower = effect["sidak_lower"],
          sidak_upper = effect["sidak_upper"], bootstrap_se = effect["bootstrap_se"],
          p_value = effect["p_value"], stringsAsFactors = FALSE
        )
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$metric, out$mode, FUN = function(p) stats::p.adjust(p, "holm"))
  out
}

revision_ablation_data <- function(baseline, treatment, model, metric) {
  keys <- c("state_id", "representation", "repeat_index")
  a <- baseline[baseline$model_id == model, c(keys, "evaluation_at", metric)]
  b <- treatment[treatment$model_id == model, c(keys, metric)]
  names(a)[names(a) == metric] <- "a"
  names(b)[names(b) == metric] <- "b"
  merge(a, b, by = keys)
}

revision_ablation_aligned <- function(results, condition, n_boot = 10000L) {
  results$parse_failure <- as.numeric(results$parse_status != "ok")
  baseline <- results[results$condition == "blind-native", , drop = FALSE]
  treatment <- results[results$condition == condition, , drop = FALSE]
  models <- unique(treatment$model_id)
  chunks <- list()
  for (model in models) {
    metrics <- c("mr_all_case", "mr_consistent", "label_agreement", "parse_failure")
    for (metric in metrics) {
      for (mode in if (metric == "mr_consistent") c("common", "marginal") else "all") {
        data <- revision_ablation_data(baseline, treatment, model, metric)
        if (metric %in% c("mr_all_case", "mr_consistent")) {
          data <- data[data$representation != "original", , drop = FALSE]
        }
        effect <- revision_interval(data$b, data$a, data$state_id, data$evaluation_at,
                                    n_boot = n_boot, seed = 20261220L + length(chunks),
                                    mode = mode, m = length(models))
        chunks[[length(chunks) + 1L]] <- data.frame(
          condition = condition, model_id = model, metric = metric, mode = mode,
          n_pairs = if (mode == "common") sum(is.finite(data$a) & is.finite(data$b)) else nrow(data), baseline = mean(data$a, na.rm = TRUE),
          treatment = mean(data$b, na.rm = TRUE), estimate = effect["estimate"],
          ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
          sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
          bootstrap_se = effect["bootstrap_se"], p_value = effect["p_value"],
          stringsAsFactors = FALSE
        )
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$condition, out$metric, out$mode,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}

revision_street_profiles <- function(results, n_boot = 10000L) {
  rows <- main_mr_failure_rows(results)
  chunks <- list()
  for (model in main_model_ids()) {
    for (street in c("Preflop", "Flop", "Turn", "River")) {
      x <- rows[rows$model_id == model & rows$evaluation_at == street, , drop = FALSE]
      for (metric in c("protocol_failure", "valid_action_flip")) {
        effect <- revision_boot_mean(x[[metric]], x$state_id, x$evaluation_at,
                                     n_boot = n_boot, seed = 20261220L + length(chunks))
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, evaluation_at = street, metric = metric, n = nrow(x),
          estimate = effect["estimate"], ci_lower = effect["ci_lower"],
          ci_upper = effect["ci_upper"], bootstrap_se = effect["bootstrap_se"],
          stringsAsFactors = FALSE
        )
      }
    }
  }
  do.call(rbind, chunks)
}

revision_unpaired_interval <- function(a, states_a, b, states_b, n_boot = 10000L,
                                       seed = 20261220L, m = 6L) {
  states_a <- as.character(states_a)
  states_b <- as.character(states_b)
  levels_a <- unique(states_a)
  levels_b <- unique(states_b)
  rows_a <- split(seq_along(states_a), states_a)
  rows_b <- split(seq_along(states_b), states_b)
  estimate <- mean(a) - mean(b)
  set.seed(as.integer(seed))
  boot <- numeric(n_boot)
  for (i in seq_len(n_boot)) {
    draw_a <- levels_a[sample.int(length(levels_a), length(levels_a), replace = TRUE)]
    draw_b <- levels_b[sample.int(length(levels_b), length(levels_b), replace = TRUE)]
    ia <- unlist(rows_a[draw_a], use.names = FALSE)
    ib <- unlist(rows_b[draw_b], use.names = FALSE)
    boot[i] <- mean(a[ia]) - mean(b[ib])
  }
  probability <- function(x) (sum(x) + 1) / (n_boot + 1L)
  c(estimate = estimate,
    ci_lower = unname(stats::quantile(boot, 0.025)),
    ci_upper = unname(stats::quantile(boot, 0.975)),
    sidak_lower = unname(stats::quantile(boot, 0.05 / (2 * m))),
    sidak_upper = unname(stats::quantile(boot, 1 - 0.05 / (2 * m))),
    bootstrap_se = stats::sd(boot),
    p_value = min(1, 2 * min(probability(boot <= 0), probability(boot >= 0))))
}

revision_street_contrasts <- function(results, n_boot = 10000L) {
  rows <- main_mr_failure_rows(results)
  streets <- c("Preflop", "Flop", "Turn", "River")
  pairs <- utils::combn(streets, 2L, simplify = FALSE)
  chunks <- list()
  for (model in main_model_ids()) {
    for (metric in c("protocol_failure", "valid_action_flip")) {
      for (pair in pairs) {
        a <- rows[rows$model_id == model & rows$evaluation_at == pair[1L],
                  c("state_id", "representation", "repeat_index", "evaluation_at", metric)]
        b <- rows[rows$model_id == model & rows$evaluation_at == pair[2L],
                  c("state_id", "representation", "repeat_index", metric)]
        names(a)[names(a) == metric] <- "a"
        names(b)[names(b) == metric] <- "b"
        effect <- revision_unpaired_interval(a$a, a$state_id, b$b, b$state_id,
                                             n_boot = n_boot, seed = 20261220L + length(chunks),
                                             m = length(pairs))
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, metric = metric, street_a = pair[1L], street_b = pair[2L],
          n_a = nrow(a), n_b = nrow(b), estimate = effect["estimate"],
          ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
          sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
          p_value = effect["p_value"], stringsAsFactors = FALSE
        )
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$model_id, out$metric,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}

revision_permutation_test <- function(data, n_boot = 10000L, seed = 20261220L) {
  state_values <- stats::aggregate(value ~ state_id + evaluation_at + is_cal, data = data, FUN = mean)
  cal <- state_values$value[state_values$is_cal]
  noncal <- state_values$value[!state_values$is_cal]
  observed <- mean(cal) - mean(noncal)
  welch <- tryCatch(stats::t.test(cal, noncal)$p.value, error = function(e) NA_real_)
  strata <- unique(state_values$evaluation_at)
  set.seed(as.integer(seed))
  exceed <- 0L
  for (b in seq_len(n_boot)) {
    permuted <- state_values
    for (street in strata) {
      idx <- which(permuted$evaluation_at == street)
      permuted$is_cal[idx] <- sample(permuted$is_cal[idx], replace = FALSE)
    }
    difference <- mean(permuted$value[permuted$is_cal]) - mean(permuted$value[!permuted$is_cal])
    exceed <- exceed + (abs(difference) >= abs(observed) - 1e-12)
  }
  c(estimate = observed, welch_p = welch, perm_p = (exceed + 1) / (n_boot + 1L))
}

revision_calibration_one <- function(baseline, treatment, model, metric, effect = FALSE, n_boot = 10000L) {
  if (effect) {
    data <- revision_ablation_data(baseline, treatment, model, metric)
    data$value <- data$b - data$a
  } else {
    data <- treatment[treatment$model_id == model,
                      c("state_id", "representation", "evaluation_at", metric)]
    names(data)[names(data) == metric] <- "value"
  }
  if (metric == "mr_all_case") data <- data[data$representation != "original", , drop = FALSE]
  data$is_cal <- data$state_id %in% revision_calibration_ids()
  test <- revision_permutation_test(data, n_boot = n_boot, seed = 20261220L + which(main_model_ids() == model))
  data.frame(
    model_id = model, metric = metric, treatment_effect = effect,
    cal_estimate = mean(data$value[data$is_cal]), noncal_estimate = mean(data$value[!data$is_cal]),
    difference = test["estimate"], welch_p = test["welch_p"], perm_p = test["perm_p"],
    stringsAsFactors = FALSE
  )
}

revision_calibration_complement <- function(results, condition, n_boot = 10000L) {
  results$parse_failure <- as.numeric(results$parse_status != "ok")
  baseline <- results[results$condition == "blind-native", , drop = FALSE]
  treatment <- results[results$condition == condition, , drop = FALSE]
  models <- unique(treatment$model_id)
  chunks <- list()
  for (model in models) {
    for (metric in c("mr_all_case", "label_agreement", "parse_failure")) {
      for (effect in c(FALSE, TRUE)) {
        chunks[[length(chunks) + 1L]] <- revision_calibration_one(
          baseline, treatment, model, metric, effect = effect, n_boot = n_boot)
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$condition <- condition
  out$p_holm <- stats::ave(out$perm_p, out$condition, out$metric, out$treatment_effect,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}

revision_action_by_legal_config <- function(results) {
  original <- results[results$representation == "original" & results$parse_status == "ok", , drop = FALSE]
  moves <- lapply(original$available_moves, split_available_moves)
  types <- lapply(moves, function(x) vapply(x, function(a) action_parts(a)$type, character(1)))
  original$has_check <- vapply(types, function(x) any(x == "check"), logical(1))
  original$has_call <- vapply(types, function(x) any(x == "call"), logical(1))
  original$has_bet_raise <- vapply(types, function(x) any(x %in% c("bet", "raise")), logical(1))
  original$action_class <- mechanism_action_class(original$parsed_action)
  classes <- c("fold", "call", "check", "bet_or_raise", "allin")
  chunks <- list()
  groups <- split(original, list(original$model_id, original$has_check,
                                original$has_call, original$has_bet_raise), drop = TRUE)
  for (x in groups) {
    counts <- table(factor(x$action_class, levels = classes))
    for (class in classes) {
      chunks[[length(chunks) + 1L]] <- data.frame(
        model_id = x$model_id[1L], has_check = x$has_check[1L], has_call = x$has_call[1L],
        has_bet_raise = x$has_bet_raise[1L], action_class = class,
        n = as.integer(counts[[class]]), n_total = nrow(x),
        proportion = as.numeric(counts[[class]]) / nrow(x), stringsAsFactors = FALSE
      )
    }
  }
  do.call(rbind, chunks)
}
