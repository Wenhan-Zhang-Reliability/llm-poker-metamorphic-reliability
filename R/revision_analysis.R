revision_calibration_ids <- function() {
  calibration <- readRDS("data/experiment/main_calibration_states.rds")
  vapply(calibration$states, function(state) state$id, character(1))
}

revision_write <- function(x, name) {
  dir.create("data/derived/revision", recursive = TRUE, showWarnings = FALSE)
  write_csv_return(x, file.path("data/derived/revision", name))
}

revision_quantiles <- function(x) {
  c(mean = mean(x, na.rm = TRUE), median = stats::median(x, na.rm = TRUE),
    iqr = stats::IQR(x, na.rm = TRUE), max = if (all(is.na(x))) NA_real_ else max(x, na.rm = TRUE))
}

revision_boot_mean <- function(values, states, strata, n_boot = 10000L, seed = 20261220L,
                               conf_level = 0.95, na_rm = FALSE) {
  if (!length(values)) {
    return(c(estimate = NA_real_, bootstrap_se = NA_real_, ci_lower = NA_real_,
             ci_upper = NA_real_, p_value = NA_real_))
  }
  states <- as.character(states)
  state_levels <- unique(states)
  strata_by_state <- tapply(as.character(strata), states, function(x) unique(x)[1L])
  if (anyNA(strata_by_state)) stop("Bootstrap strata must be unique by state.", call. = FALSE)
  groups <- suppressWarnings(split(state_levels, strata_by_state[state_levels])
  )
  rows_by_state <- split(seq_along(states), states)
  values <- as.numeric(values)
  set.seed(as.integer(seed))
  boot <- numeric(n_boot)
  for (b in seq_len(n_boot)) {
    draw <- unlist(lapply(groups, function(x) x[sample.int(length(x), length(x), replace = TRUE)]),
                   use.names = FALSE)
    indices <- unlist(rows_by_state[draw], use.names = FALSE)
    boot[b] <- if (na_rm) mean(values[indices], na.rm = TRUE) else mean(values[indices])
  }
  alpha <- (1 - conf_level) / 2
  probability <- function(x) (sum(x) + 1) / (n_boot + 1L)
  center <- if (na_rm) mean(values, na.rm = TRUE) else mean(values)
  c(estimate = center, bootstrap_se = stats::sd(boot),
    ci_lower = unname(stats::quantile(boot, alpha)),
    ci_upper = unname(stats::quantile(boot, 1 - alpha)),
    p_value = min(1, 2 * min(probability(boot <= 0), probability(boot >= 0))))
}

revision_boot_delta <- function(rows, value, n_boot = 10000L, seed = 20261220L,
                                conf_level = 0.95, na_rm = FALSE) {
  revision_boot_mean(rows[[value]], rows$state_id, rows$evaluation_at,
                     n_boot = n_boot, seed = seed, conf_level = conf_level, na_rm = na_rm)
}

revision_adjusted_ci <- function(boot, estimate, conf_level) {
  alpha <- 1 - conf_level
  c(lower = unname(stats::quantile(boot, alpha / 2)),
    upper = unname(stats::quantile(boot, 1 - alpha / 2)))
}

revision_glm_effects <- function(rows, outcome, extended = FALSE,
                                 cluster_type = c("response", "state")) {
  cluster_type <- match.arg(cluster_type)
  data <- rows
  data$model_id <- factor(data$model_id)
  data$representation <- factor(data$representation, levels = c("suits", "chips"))
  data$evaluation_at <- factor(data$evaluation_at)
  moves <- lapply(data$available_moves, split_available_moves)
  move_types <- lapply(moves, function(x) vapply(x, function(a) action_parts(a)$type, character(1)))
  data$has_check <- vapply(move_types, function(x) any(x == "check"), logical(1))
  data$has_call <- vapply(move_types, function(x) any(x == "call"), logical(1))
  data$has_bet_raise <- vapply(move_types, function(x) any(x %in% c("bet", "raise")), logical(1))
  data$phase <- factor(data$phase)
  rhs <- "model_id + representation + evaluation_at + legal_action_count"
  if (extended) rhs <- paste(rhs, "+ has_check + has_call + has_bet_raise + phase")
  formula <- stats::as.formula(paste(outcome, "~", rhs))
  fit <- stats::glm(formula, data = data, family = stats::binomial())
  response_id <- if (cluster_type == "state") {
    as.character(data$state_id)
  } else {
    paste(data$state_id, data$model_id, data$repeat_index, sep = ":")
  }
  robust <- cluster_robust_vcov(fit, response_id)
  coefficients <- summary(fit)$coefficients
  coefficients[, "Std. Error"] <- sqrt(diag(robust))
  coefficients[, "z value"] <- coefficients[, "Estimate"] / coefficients[, "Std. Error"]
  coefficients[, "Pr(>|z|)"] <- 2 * stats::pnorm(abs(coefficients[, "z value"]), lower.tail = FALSE)
  out <- data.frame(
    outcome = outcome, extended = extended, cluster_type = cluster_type,
    term = rownames(coefficients), estimate = coefficients[, "Estimate"],
    se = coefficients[, "Std. Error"], z = coefficients[, "z value"],
    p_value = coefficients[, "Pr(>|z|)"], stringsAsFactors = FALSE
  )
  out$odds_ratio <- exp(out$estimate)
  out$or_ci_lower <- exp(out$estimate - stats::qnorm(0.975) * out$se)
  out$or_ci_upper <- exp(out$estimate + stats::qnorm(0.975) * out$se)
  out$n <- nrow(data)
  out$n_clusters <- length(unique(response_id))
  out$formula <- paste(deparse(formula), collapse = " ")
  out
}

revision_failure_glm_all <- function(results) {
  rows <- main_mr_failure_rows(results)
  specifications <- list(
    list(outcome = "mr_failure", rows = rows),
    list(outcome = "protocol_failure", rows = rows),
    list(outcome = "valid_action_flip", rows = rows[rows$protocol_failure == 0L, , drop = FALSE])
  )
  out <- list()
  for (spec in specifications) {
    for (extended in c(FALSE, TRUE)) {
      for (cluster in c("state", "response")) {
        out[[length(out) + 1L]] <- revision_glm_effects(
          spec$rows, spec$outcome, extended = extended, cluster_type = cluster)
      }
    }
  }
  do.call(rbind, out)
}

revision_metric_values <- function(x) {
  transformed <- x$representation != "original"
  valid <- transformed & x$parse_status == "ok" & !is.na(x$mr_consistent)
  data.frame(
    n = nrow(x), n_transformed = sum(transformed), n_valid = sum(valid),
    label_agreement = mean(as.numeric(x$label_agreement)),
    label_agreement_conditional = mean(x$label_agreement_conditional, na.rm = TRUE),
    parse_failure_rate = mean(x$parse_status != "ok"),
    mr_all_case = mean(x$mr_all_case[transformed]),
    mr_conditional = mean(x$mr_consistent[valid])
  )
}

revision_metrics_with_ci <- function(results, n_boot = 10000L) {
  results <- add_main_reliability_metrics(results)
  results$parse_failure_rate <- as.numeric(results$parse_status != "ok")
  chunks <- list()
  for (model in main_model_ids()) {
    for (representation in c("pooled", "original", "suits", "chips")) {
      x <- results[results$model_id == model &
                   (representation == "pooled" | results$representation == representation), , drop = FALSE]
      points <- revision_metric_values(x)
      for (metric in c("label_agreement", "label_agreement_conditional", "parse_failure_rate",
                       "mr_all_case", "mr_conditional")) {
        if (metric %in% c("mr_all_case", "mr_conditional")) {
          rows <- x[x$representation != "original", , drop = FALSE]
          if (metric == "mr_conditional") rows <- rows[!is.na(rows$mr_consistent), , drop = FALSE]
          value_name <- if (metric == "mr_conditional") "mr_consistent" else metric
          values <- rows[[value_name]]
          na_rm <- metric == "mr_conditional"
        } else if (metric == "label_agreement_conditional") {
          rows <- x
          values <- rows[[metric]]
          na_rm <- TRUE
        } else {
          rows <- x
          values <- rows[[metric]]
          na_rm <- FALSE
        }
        boot <- revision_boot_mean(values, rows$state_id, rows$evaluation_at,
                                   n_boot = n_boot, seed = 20261220L + which(main_model_ids() == model) +
                                     match(representation, c("pooled", "original", "suits", "chips")) +
                                     match(metric, c("label_agreement", "label_agreement_conditional",
                                                     "parse_failure_rate", "mr_all_case", "mr_conditional")),
                                   na_rm = na_rm)
        chunks[[length(chunks) + 1L]] <- data.frame(
          model_id = model, representation = representation, metric = metric,
          points[1L, c("n", "n_transformed", "n_valid")],
          estimate = points[[metric]], ci_lower = boot["ci_lower"], ci_upper = boot["ci_upper"],
          bootstrap_se = boot["bootstrap_se"], n_boot = n_boot, stringsAsFactors = FALSE
        )
      }
    }
  }
  do.call(rbind, chunks)
}
