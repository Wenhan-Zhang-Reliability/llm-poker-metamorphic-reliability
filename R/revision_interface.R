revision_interface_models <- function() {
  c("qwen25-0.5b", "qwen25-1.5b", "qwen25-3b", "gemma2-2b", "deepseek-flash")
}

revision_failure_subset <- function(results, model, representation) {
  if (representation == "original") {
    empty <- results[0L, , drop = FALSE]
    empty$mr_all_case <- numeric(0L)
    empty$mr_consistent <- logical(0L)
    empty$protocol_failure <- numeric(0L)
    empty$valid_action_flip <- numeric(0L)
    return(empty)
  }
  all_failure <- main_mr_failure_rows(results[results$model_id == model, , drop = FALSE])
  if (representation == "pooled_mr") {
    return(all_failure[all_failure$representation != "original", , drop = FALSE])
  }
  all_failure[all_failure$representation == representation, , drop = FALSE]
}

revision_interface_summary_one <- function(results, family, model, representation, n_boot) {
  x <- results[results$model_id == model & results$representation == representation, , drop = FALSE]
  failure <- revision_failure_subset(results, model, representation)
  metrics <- list(
    label_agreement = list(rows = x, values = as.numeric(x$label_agreement), na_rm = FALSE),
    mr_all_case = list(rows = failure, values = failure$mr_all_case, na_rm = FALSE),
    mr_conditional = list(rows = failure[!is.na(failure$mr_consistent), , drop = FALSE],
                          values = failure$mr_consistent[!is.na(failure$mr_consistent)], na_rm = TRUE),
    valid_pair_rate = list(rows = failure, values = 1 - failure$protocol_failure, na_rm = FALSE),
    protocol_failure = list(rows = failure, values = failure$protocol_failure, na_rm = FALSE),
    valid_action_flip = list(rows = failure, values = failure$valid_action_flip, na_rm = FALSE)
  )
  chunks <- lapply(names(metrics), function(metric) {
    if (!nrow(failure) && metric != "label_agreement") {
      return(data.frame(
        prompt_family = family, model_id = model, representation = representation,
        metric = metric, n = nrow(x), n_transformed = 0L, n_valid_pairs = 0L,
        estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_, bootstrap_se = NA_real_,
        stringsAsFactors = FALSE
      ))
    }
    if (metric == "mr_conditional" && all(is.na(failure$mr_consistent))) {
      return(data.frame(
        prompt_family = family, model_id = model, representation = representation,
        metric = metric, n = nrow(x), n_transformed = nrow(failure), n_valid_pairs = 0L,
        estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_, bootstrap_se = NA_real_,
        stringsAsFactors = FALSE
      ))
    }
    spec <- metrics[[metric]]
    effect <- revision_boot_mean(spec$values, spec$rows$state_id, spec$rows$evaluation_at,
                                 n_boot = n_boot, seed = 20261220L + length(metric) +
                                   which(revision_interface_models() == model), na_rm = spec$na_rm)
    data.frame(
      prompt_family = family, model_id = model, representation = representation,
      metric = metric, n = nrow(x), n_transformed = nrow(failure),
      n_valid_pairs = sum(!is.na(failure$mr_consistent)),
      estimate = effect["estimate"], ci_lower = effect["ci_lower"],
      ci_upper = effect["ci_upper"], bootstrap_se = effect["bootstrap_se"],
      stringsAsFactors = FALSE
    )
  })
  do.call(rbind, chunks)
}

revision_interface_summary <- function(canonical, native, n_boot = 10000L) {
  canonical$prompt_family <- "canonical-compact"
  native$prompt_family <- "pokerbench-native"
  chunks <- list()
  for (family in c("canonical-compact", "pokerbench-native")) {
    data <- if (family == "canonical-compact") canonical else native
    representations <- if (family == "canonical-compact") c("original", "suits", "chips", "json") else c("original", "suits", "chips")
    for (model in revision_interface_models()) {
      for (representation in representations) {
        chunks[[length(chunks) + 1L]] <- revision_interface_summary_one(
          data, family, model, representation, n_boot = n_boot)
      }
    }
  }
  do.call(rbind, chunks)
}

revision_interface_contrasts <- function(canonical, native, n_boot = 10000L) {
  canonical <- add_main_reliability_metrics(canonical)
  native <- add_main_reliability_metrics(native)
  canonical$parse_failure <- as.numeric(canonical$parse_status != "ok")
  native$parse_failure <- as.numeric(native$parse_status != "ok")
  canonical$prompt_family <- "canonical-compact"
  native$prompt_family <- "pokerbench-native"
  combined <- rbind(canonical, native)
  combined$parse_failure <- as.numeric(combined$parse_status != "ok")
  metrics <- c("mr_all_case", "mr_consistent", "label_agreement",
               "parse_failure", "protocol_failure", "valid_action_flip")
  chunks <- list()
  append_effect <- function(model, comparison, representation, a, b, a_full, b_full,
                            metric, keys, other_rep = representation) {
    if (representation == "original" && !metric %in% c("label_agreement", "parse_failure")) {
      effect <- c(estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_,
                  sidak_lower = NA_real_, sidak_upper = NA_real_, bootstrap_se = NA_real_, p_value = NA_real_)
    } else {
      if (metric %in% c("protocol_failure", "valid_action_flip")) {
        aa <- revision_failure_subset(a_full, model, representation)
        bb <- revision_failure_subset(b_full, model, other_rep)
        first <- aa[c(keys, "evaluation_at", metric)]
        second <- bb[c(keys, metric)]
      } else {
        required <- c(keys, "evaluation_at", metric)
        if (!all(required %in% names(a))) {
          stop("Missing fields in ", model, " ", comparison, " ", representation, " ", metric, ": ",
               paste(setdiff(required, names(a)), collapse = ", "), call. = FALSE)
        }
        first <- a[c(keys, "evaluation_at", metric)]
        second <- b[c(keys, metric)]
      }
      names(first)[names(first) == metric] <- "a"
      names(second)[names(second) == metric] <- "b"
      data <- merge(first, second, by = keys)
      effect <- revision_interval(data$a, data$b, data$state_id, data$evaluation_at,
                                  n_boot = n_boot, seed = 20261220L + length(chunks),
                                  mode = if (metric == "mr_consistent") "common" else "all",
                                  m = length(revision_interface_models()))
    }
    chunks[[length(chunks) + 1L]] <<- data.frame(
      model_id = model, comparison = comparison, representation = representation,
      metric = metric, n_a = nrow(a), n_b = nrow(b), estimate = effect["estimate"],
      ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
      sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
      bootstrap_se = effect["bootstrap_se"], p_value = effect["p_value"],
      stringsAsFactors = FALSE
    )
  }

  for (model in revision_interface_models()) {
    for (representation in c("original", "suits", "chips", "pooled_mr")) {
      a <- combined[combined$model_id == model & combined$prompt_family == "pokerbench-native", , drop = FALSE]
      b <- combined[combined$model_id == model & combined$prompt_family == "canonical-compact", , drop = FALSE]
      a_full <- a
      b_full <- b
      if (representation != "pooled_mr") {
        a <- a[a$representation == representation, , drop = FALSE]
        b <- b[b$representation == representation, , drop = FALSE]
      } else {
        a <- a[a$representation != "original", , drop = FALSE]
        b <- b[b$representation != "original", , drop = FALSE]
      }
      for (metric in metrics) {
        append_effect(model, "native-minus-compact", representation, a, b, a_full, b_full, metric,
                      c("state_id", "representation", "repeat_index"))
      }
    }

    for (comparison in c("json-minus-original", "json-minus-suits", "json-minus-chips")) {
      other <- sub("^json-minus-", "", comparison)
      a <- canonical[canonical$model_id == model & canonical$representation == "json", , drop = FALSE]
      b <- canonical[canonical$model_id == model & canonical$representation == other, , drop = FALSE]
      a_full <- canonical[canonical$model_id == model, , drop = FALSE]
      b_full <- a_full
      for (metric in metrics) {
        if (comparison == "json-minus-original" && !metric %in% c("label_agreement", "parse_failure")) {
          effect <- c(estimate = NA_real_, ci_lower = NA_real_, ci_upper = NA_real_,
                      sidak_lower = NA_real_, sidak_upper = NA_real_, bootstrap_se = NA_real_, p_value = NA_real_)
          chunks[[length(chunks) + 1L]] <- data.frame(
            model_id = model, comparison = comparison, representation = "json",
            metric = metric, n_a = nrow(a), n_b = nrow(b), estimate = effect["estimate"],
            ci_lower = effect["ci_lower"], ci_upper = effect["ci_upper"],
            sidak_lower = effect["sidak_lower"], sidak_upper = effect["sidak_upper"],
            bootstrap_se = effect["bootstrap_se"], p_value = effect["p_value"],
            stringsAsFactors = FALSE
          )
        } else {
          append_effect(model, comparison, "json", a, b, a_full, b_full, metric,
                        c("state_id", "repeat_index"), other_rep = other)
        }
      }
    }
  }
  out <- do.call(rbind, chunks)
  out$p_holm <- stats::ave(out$p_value, out$comparison, out$representation, out$metric,
                            FUN = function(p) stats::p.adjust(p, "holm"))
  out
}
