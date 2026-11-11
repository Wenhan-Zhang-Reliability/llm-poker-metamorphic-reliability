pilot_result_success <- function(parse_status) {
  status <- tolower(as.character(parse_status))
  !is.na(status) & !status %in% c("no_match", "ambiguous", "error", "failed", "invalid")
}

summarize_pilot_results <- function(results) {
  if (!"parse_status" %in% names(results) && "status" %in% names(results)) {
    results$parse_status <- results$status
  }
  if (!"legal" %in% names(results) && "illegal" %in% names(results)) {
    results$legal <- !as.logical(results$illegal)
  }
  required <- c("state_id", "model_id", "representation", "parse_status",
                "label_agreement", "mr_consistent", "legal")
  missing <- setdiff(required, names(results))
  if (length(missing)) {
    stop("Pilot results are missing fields: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  if (!nrow(results)) stop("Pilot results are empty.", call. = FALSE)
  success <- pilot_result_success(results$parse_status)
  legal <- as.logical(results$legal)
  illegal <- success & !legal
  illegal[is.na(illegal)] <- FALSE
  groups <- unique(results[c("model_id", "representation")])
  rows <- lapply(seq_len(nrow(groups)), function(i) {
    selected <- results$model_id == groups$model_id[i] &
      results$representation == groups$representation[i]
    data.frame(
      model_id = groups$model_id[i],
      representation = groups$representation[i],
      n = sum(selected),
      n_states = length(unique(results$state_id[selected])),
      label_agreement = mean(as.logical(results$label_agreement[selected]), na.rm = TRUE),
      mr_consistent = mean(as.logical(results$mr_consistent[selected]), na.rm = TRUE),
      parse_failure_rate = mean(!success[selected]),
      illegal_rate = mean(illegal[selected]),
      stringsAsFactors = FALSE
    )
  })
  summary <- do.call(rbind, rows)
  representation_order <- c("original", "suits", "chips", "json")
  summary[order(summary$model_id,
                match(summary$representation, representation_order, nomatch = length(representation_order) + 1L)), ,
          drop = FALSE]
}

cluster_bootstrap_pilot <- function(results, n_boot = 1000L, seed = 20261020L,
                                    conf_level = 0.95,
                                    metric = c("label_agreement", "mr_consistent", "mr_all_case",
                                               "label_agreement_conditional", "repeat_all_case",
                                               "repeat_conditional", "delta_all", "delta_conditional"),
                                    group_vars = c("model_id", "representation"), strata_var = NULL) {
  metric <- match.arg(metric)
  n_boot <- as.integer(n_boot)
  if (is.na(n_boot) || n_boot < 1L) stop("n_boot must be a positive integer.", call. = FALSE)
  if (!is.numeric(conf_level) || length(conf_level) != 1L ||
      !is.finite(conf_level) || conf_level <= 0 || conf_level >= 1) {
    stop("conf_level must be in (0, 1).", call. = FALSE)
  }
  required <- c("state_id", group_vars, metric)
  missing <- setdiff(required, names(results))
  if (length(missing)) {
    stop("Pilot results are missing fields: ", paste(missing, collapse = ", "), call. = FALSE)
  }
  values <- as.numeric(results[[metric]])
  keep <- is.finite(values) & !is.na(results$state_id) & stats::complete.cases(results[group_vars])
  results <- results[keep, , drop = FALSE]
  values <- values[keep]
  if (!nrow(results)) stop("No complete rows for bootstrap.", call. = FALSE)
  keys <- do.call(paste, c(results[group_vars], sep = "\r"))
  groups <- unique(results[group_vars])
  group_keys <- do.call(paste, c(groups, sep = "\r"))
  factor_keys <- factor(keys, levels = group_keys)
  clusters <- unique(as.character(results$state_id))
  rows_by_cluster <- split(seq_len(nrow(results)), as.character(results$state_id))
  if (!is.null(strata_var)) {
    if (length(strata_var) != 1L || !strata_var %in% names(results)) stop("Unknown bootstrap stratum.", call. = FALSE)
    if (anyNA(results[[strata_var]])) stop("Bootstrap strata cannot be missing.", call. = FALSE)
  }
  strata_groups <- if (is.null(strata_var)) NULL else suppressWarnings(split(clusters, results[[strata_var]]))
  set.seed(as.integer(seed))
  boot <- matrix(NA_real_, n_boot, length(group_keys),
                 dimnames = list(NULL, group_keys))
  for (b in seq_len(n_boot)) {
    if (is.null(strata_var)) {
      draw <- clusters[sample.int(length(clusters), length(clusters), replace = TRUE)]
    } else {
      draw <- unlist(lapply(strata_groups, function(x) {
        x[sample.int(length(x), length(x), replace = TRUE)]
      }), use.names = FALSE)
    }
    indices <- unlist(rows_by_cluster[draw], use.names = FALSE)
    means <- tapply(values[indices], factor_keys[indices], mean)
    boot[b, ] <- as.numeric(means)
  }
  estimates <- as.numeric(tapply(values, factor_keys, mean))
  ci <- apply(boot, 2L, stats::quantile, probs = c((1 - conf_level) / 2, (1 + conf_level) / 2),
              na.rm = TRUE, names = FALSE, type = 7)
  n_rows <- as.integer(table(factor_keys)[group_keys])
  n_states <- vapply(group_keys, function(key) {
    length(unique(results$state_id[keys == key]))
  }, integer(1))
  data.frame(
    groups,
    n_rows = n_rows,
    n_states = n_states,
    estimate = estimates,
    bootstrap_se = apply(boot, 2L, stats::sd, na.rm = TRUE),
    ci_lower = ci[1L, ],
    ci_upper = ci[2L, ],
    n_boot = n_boot,
    conf_level = conf_level,
    stringsAsFactors = FALSE
  )
}

pilot_results_summary <- summarize_pilot_results
bootstrap_pilot_results <- cluster_bootstrap_pilot
