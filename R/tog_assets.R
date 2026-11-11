tog_model_labels <- function() {
  c(
    "qwen25-3b" = "Qwen2.5-3B", "gemma2-2b" = "Gemma2-2B",
    "deepseek-flash" = "DS V4.1 Flash", "deepseek-v4-pro" = "DS V4 Pro",
    "kimi-for-coding" = "K2.8 Preview", "k3.1-pro" = "K3.1 Pro",
    "gpt-6-luna" = "GPT-6 Luna", "gpt-6-sol" = "GPT-6 Sol",
    "claude-haiku-5.5" = "Claude Haiku 5.5", "claude-sonnet-5.5" = "Claude Sonnet 5.5"
  )
}

tog_model_label <- function(ids) {
  labels <- unname(tog_model_labels()[ids])
  ifelse(is.na(labels), ids, labels)
}

tog_model_colors <- function() {
  c(`qwen25-3b` = "#666666", `gemma2-2b` = "#999999", `deepseek-flash` = "#2878B5",
    `deepseek-v4-pro` = "#1B4F72", `kimi-for-coding` = "#3C9A62", `k3.1-pro` = "#1D6940",
    `gpt-6-luna` = "#E58B3A", `gpt-6-sol` = "#B95F16", `claude-haiku-5.5` = "#9B72CF",
    `claude-sonnet-5.5` = "#68428C")
}

tog_save_plot <- function(name, draw, width = 8, height = 5) {
  directory <- file.path("paper", "tog", "figures")
  dir.create(directory, recursive = TRUE, showWarnings = FALSE)
  for (extension in c("pdf", "png")) {
    path <- file.path(directory, paste0(name, ".", extension))
    if (extension == "pdf") {
      grDevices::pdf(path, width = width, height = height, onefile = FALSE)
    } else {
      grDevices::png(path, width = width * 180, height = height * 180, res = 180)
    }
    tryCatch(draw(), finally = grDevices::dev.off())
  }
  invisible(TRUE)
}

tog_forest <- function(data, labels = NULL, main = "", color = "#2878B5", xlim = NULL) {
  if (is.null(labels)) labels <- tog_model_label(data$model_id)
  n <- nrow(data)
  y <- rev(seq_len(n))
  estimate <- 100 * data$estimate
  lower <- 100 * data$ci_lower
  upper <- 100 * data$ci_upper
  if (is.null(xlim)) {
    range <- range(c(lower, upper, 0), na.rm = TRUE)
    xlim <- range + c(-1.5, 1.5)
  }
  graphics::plot(NA, xlim = xlim, ylim = c(0.5, n + 0.5), yaxt = "n", xlab = "",
                 ylab = "", main = main, bty = "n")
  graphics::abline(v = 0, lty = 2, col = "#666666")
  significant <- !is.na(data$p_holm) & data$p_holm < 0.05
  colors <- ifelse(significant, color, "#9A9A9A")
  graphics::segments(lower, y, upper, y, col = colors, lwd = 2)
  graphics::points(estimate, y, pch = 19, col = colors, cex = 1.15)
  graphics::axis(2, at = y, labels = labels, las = 1, tick = FALSE)
  graphics::mtext("Effect (percentage points)", side = 1, line = 2.5)
}

tog_escape <- function(x) {
  x <- as.character(x)
  x <- gsub("\\", "\\textbackslash{}", x, fixed = TRUE)
  x <- gsub("&", "\\&", x, fixed = TRUE)
  x <- gsub("%", "\\%", x, fixed = TRUE)
  x <- gsub("$", "\\$", x, fixed = TRUE)
  x <- gsub("#", "\\#", x, fixed = TRUE)
  x <- gsub("_", "\\_", x, fixed = TRUE)
  x <- gsub("{", "\\{", x, fixed = TRUE)
  x <- gsub("}", "\\}", x, fixed = TRUE)
  x
}

tog_write_table <- function(rows, align, caption, label, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  header <- paste(tog_escape(names(rows)), collapse = " & ")
  body <- vapply(seq_len(nrow(rows)), function(i) {
    paste(vapply(rows[i, , drop = FALSE], tog_escape, character(1)), collapse = " & ")
  }, character(1))
  lines <- c("\\begin{table*}[!t]", "\\centering", "\\small",
             paste0("\\caption{", tog_escape(caption), "}"), paste0("\\label{", label, "}"),
             paste0("\\begin{tabular}{", align, "}"), "\\toprule",
             paste0(header, " \\\\"), "\\midrule", paste0(body, " \\\\"),
             "\\bottomrule", "\\end{tabular}", "\\end{table*}")
  writeLines(lines, path, useBytes = TRUE)
}

tog_percent <- function(x) sprintf("%.1f", 100 * x)
tog_effect <- function(x) sprintf("%+.2f", 100 * x)
tog_effect_cell <- function(data, index, metric = "estimate", ci = TRUE) {
  value <- tog_effect(data[[metric]][index])
  if (ci) value <- paste0(value, " [", tog_effect(data$ci_lower[index]), ", ", tog_effect(data$ci_upper[index]), "]")
  if (!is.na(data$p_holm[index]) && data$p_holm[index] < 0.05) value <- paste0(value, "*")
  value
}

tog_build_figures <- function() {
  tog_save_plot("fig1_framework", function() {
    graphics::par(mar = c(1, 1, 1, 1))
    graphics::plot.new()
    graphics::plot.window(xlim = c(0, 10), ylim = c(0, 4))
    labels <- c("Fixed decision\nstates", "Semantics-preserving\ntransformations", "Repeated LLM\ndecision calls",
                "Legal-action\nparser", "Reliability metrics and\nfailure decomposition")
    details <- c("600 states", "original / suits / chips", "10 models; 2 repeats",
                 "valid / invalid / ambiguous", "MR, label, repeat, protocol")
    x <- seq(1, 9, length.out = 5)
    fills <- rep(c("#EAF2F8", "#EAF6EE"), length.out = 5)
    for (i in seq_along(x)) {
      graphics::rect(x[i] - 0.85, 1.65, x[i] + 0.85, 3.05, col = fills[i], border = "#35546D", lwd = 1.5)
      graphics::text(x[i], 2.55, labels[i], cex = 0.9)
      graphics::text(x[i], 1.2, details[i], cex = 0.75, col = "#555555")
      if (i < 5) graphics::arrows(x[i] + 0.85, 2.35, x[i + 1] - 0.85, 2.35,
                                  length = 0.08, lwd = 1.5, col = "#526675")
    }
  }, width = 10, height = 3.4)

  summary <- read.csv("data/derived/main_native/summary_by_model.csv", stringsAsFactors = FALSE)
  tog_save_plot("fig2_mr_label", function() {
    colors <- tog_model_colors()[summary$model_id]
    graphics::par(mar = c(4.5, 4.5, 2, 1))
    graphics::plot(100 * summary$label_agreement, 100 * summary$mr_all_case,
                   xlim = c(24, 74), ylim = c(53, 100), pch = 19, cex = 1.4, col = colors,
                   xlab = "PokerBench label agreement (%)", ylab = "All-case MR consistency (%)",
                   main = "", bty = "l")
    offsets <- c(`qwen25-3b` = 1.7, `gemma2-2b` = 1.7, `deepseek-flash` = 2.5, `deepseek-v4-pro` = -2.1,
                 `kimi-for-coding` = -2.1, `k3.1-pro` = 1.7, `gpt-6-luna` = -2.1, `gpt-6-sol` = -2.2,
                 `claude-haiku-5.5` = -2.1, `claude-sonnet-5.5` = 1.7)
    graphics::text(100 * summary$label_agreement, 100 * summary$mr_all_case + offsets[summary$model_id],
                   tog_model_label(summary$model_id), cex = 0.75, col = colors)
  }, width = 8, height = 6)

  failure <- read.csv("data/derived/main_native/failure_decomposition.csv", stringsAsFactors = FALSE)
  failure <- failure[match(names(tog_model_labels()), failure$model_id), ]
  tog_save_plot("fig3_failure_decomposition", function() {
    values <- rbind(100 * (1 - failure$failure_rate), 100 * failure$protocol_failure_rate,
                    100 * failure$valid_action_flip_rate)
    graphics::par(mar = c(9, 8.5, 1.5, 1))
    graphics::barplot(values, names.arg = tog_model_label(failure$model_id), horiz = TRUE,
                      col = c("#D9E2E8", "#C44E52", "#E8A34A"), border = NA,
                      xlab = "Percentage of transformed evaluations", xlim = c(0, 100),
                      main = "", las = 1, cex.names = 0.8)
    graphics::legend("bottom", inset = c(0, -0.26), xpd = TRUE, horiz = TRUE,
                     legend = c("Consistent", "Protocol failure", "Valid action flip"),
                     fill = c("#D9E2E8", "#C44E52", "#E8A34A"), border = NA, bty = "n", cex = 0.8)
  }, width = 9, height = 6.5)

  family <- read.csv("data/derived/main_native/paired_family_contrasts.csv", stringsAsFactors = FALSE)
  family$labels <- paste(tog_model_label(family$model_a), "-", tog_model_label(family$model_b))
  tog_save_plot("fig4_family_contrasts", function() {
    graphics::par(mar = c(4.5, 16.5, 1.5, 1))
    tog_forest(family, labels = family$labels, main = "")
  }, width = 9.5, height = 4.5)

  tog_save_plot("fig5_prompt_effects", function() {
    graphics::par(mfrow = c(2, 2), mar = c(4, 10, 2.5, 1), oma = c(1, 0, 1, 0))
    for (metric in c("mr_all_case", "parse_failure")) {
      for (condition in c("invariance-hint", "strict-output")) {
        data <- read.csv(file.path("data/derived/ablation", condition,
                                   paste0("contrasts_", metric, ".csv")), stringsAsFactors = FALSE)
        metric_label <- c(mr_all_case = "All-case MR", parse_failure = "Parse failure")[[metric]]
        condition_label <- if (condition == "invariance-hint") "Invariance hint" else "Strict output"
        color <- if (condition == "invariance-hint") "#2878B5" else "#3C9A62"
        tog_forest(data, main = paste(condition_label, "-", metric_label), color = color)
      }
    }
  }, width = 14, height = 9)

  calibration <- list()
  full <- list()
  for (condition in c("invariance-hint", "strict-output")) {
    calibration[[condition]] <- read.csv(file.path("data/derived/ablation", condition,
                                                   "calibration_contrasts_mr_all_case.csv"), stringsAsFactors = FALSE)
    full[[condition]] <- read.csv(file.path("data/derived/ablation", condition,
                                            "contrasts_mr_all_case.csv"), stringsAsFactors = FALSE)
  }
  tog_save_plot("fig6_calibration_full", function() {
    graphics::par(mar = c(4.5, 4.5, 2, 1))
    plot_data <- list()
    for (condition in names(calibration)) {
      a <- calibration[[condition]]
      b <- full[[condition]]
      index <- match(a$model_id, b$model_id)
      plot_data[[condition]] <- data.frame(model_id = a$model_id, condition = condition,
                                           calibration = 100 * a$estimate, full = 100 * b$estimate[index],
                                           stringsAsFactors = FALSE)
    }
    data <- do.call(rbind, plot_data)
    colors <- ifelse(data$condition == "invariance-hint", "#2878B5", "#3C9A62")
    graphics::plot(data$calibration, data$full, xlim = c(-25, 27), ylim = c(-15, 27),
                   pch = ifelse(data$condition == "invariance-hint", 19, 17), col = colors,
                   cex = 1.2, xlab = "60-state calibration effect (percentage points)",
                   ylab = "Full 600-state effect (percentage points)",
                   main = "", bty = "l")
    graphics::abline(0, 1, lty = 2, col = "#777777")
    graphics::abline(h = 0, v = 0, col = "#BBBBBB")
    labelled <- abs(data$calibration) > 5 | abs(data$full) > 3
    graphics::text(data$calibration[labelled], data$full[labelled] + 1.3,
                   tog_model_label(data$model_id[labelled]), cex = 0.68, col = colors[labelled])
    graphics::legend("topleft", legend = c("Invariance hint", "Strict output"),
                     col = c("#2878B5", "#3C9A62"), pch = c(19, 17), bty = "n")
  }, width = 8, height = 6)
}

tog_build_tables <- function() {
  directory <- file.path("paper", "tog", "tables")
  results <- read.csv("data/derived/main_native/combined_results.csv", stringsAsFactors = FALSE)
  summary <- read.csv("data/derived/main_native/summary_by_model.csv", stringsAsFactors = FALSE)
  ci <- read.csv("data/derived/main_native/bootstrap_mr_all_case.csv", stringsAsFactors = FALSE)
  mr_rows <- main_mr_failure_rows(results)
  valid <- aggregate(protocol_failure ~ model_id, data = mr_rows, FUN = function(x) sum(x == 0L))
  names(valid)[2L] <- "valid_pairs"
  summary <- merge(summary, ci[c("model_id", "ci_lower", "ci_upper")], by = "model_id")
  summary <- merge(summary, valid, by = "model_id")
  summary <- summary[match(names(tog_model_labels()), summary$model_id), ]
  main <- data.frame(
    Model = tog_model_label(summary$model_id), Responses = summary$n, `MR pairs` = 2400L,
    `Valid pairs` = summary$valid_pairs,
    Label = tog_percent(summary$label_agreement),
    `Parse fail.` = tog_percent(summary$parse_failure_rate),
    `All-case MR [95% CI]` = paste0(tog_percent(summary$mr_all_case), " [",
                                    tog_percent(summary$ci_lower), ", ", tog_percent(summary$ci_upper), "]"),
    `Cond. MR` = tog_percent(summary$mr_conditional), check.names = FALSE
  )
  tog_write_table(main, "lrrrrrrr", "Main PokerBench-native results. Each model has 3,600 responses and 2,400 MR pairs. Conditional MR is pooled over valid pairs only.",
                  "tab:main-results", file.path(directory, "main_results.tex"))

  family <- read.csv("data/derived/main_native/paired_family_contrasts.csv", stringsAsFactors = FALSE)
  family_rows <- data.frame(
    Comparison = paste(tog_model_label(family$model_a), "-", tog_model_label(family$model_b)),
    `Difference [95% CI]` = paste0(tog_effect(family$estimate), " [", tog_effect(family$ci_lower), ", ",
                                   tog_effect(family$ci_upper), "]"),
    `Holm p` = sprintf("%.3f", family$p_holm), check.names = FALSE
  )
  tog_write_table(family_rows, "llr", "Paired within-family differences in all-case MR, in percentage points.",
                  "tab:family", file.path(directory, "family_contrasts.tex"))

  repeat_rows <- main_original_repeat_rows(results)
  repeat_summary <- aggregate(cbind(repeat_all_case, repeat_conditional) ~ model_id,
                              data = repeat_rows, FUN = mean, na.rm = TRUE)
  repeat_contrast <- main_mr_repeat_contrasts(results, n_boot = 10000L)
  repeat_summary <- merge(repeat_summary, repeat_contrast, by = "model_id")
  repeat_summary <- repeat_summary[match(names(tog_model_labels()), repeat_summary$model_id), ]
  repeat_table <- data.frame(
    Model = tog_model_label(repeat_summary$model_id),
    `Repeat all-case` = tog_percent(repeat_summary$repeat_all_case),
    `Repeat conditional` = tog_percent(repeat_summary$repeat_conditional),
    `MR minus repeat [95% CI]` = paste0(tog_effect(repeat_summary$estimate), " [",
                                       tog_effect(repeat_summary$ci_lower), ", ",
                                       tog_effect(repeat_summary$ci_upper), "]"),
    check.names = FALSE
  )
  tog_write_table(repeat_table, "llll", "Original-representation repeat agreement and the paired MR-minus-repeat difference. Each model has 600 original repeat pairs and 2,400 MR comparisons.",
                  "tab:repeat-baseline", file.path(directory, "repeat_baseline.tex"))

  sonnet_conditions <- c("blind-native", "invariance-hint", "strict-output")
  sonnet_chunks <- lapply(sonnet_conditions, function(condition) {
    source <- if (condition == "blind-native") results else {
      read.csv(file.path("data/derived/ablation", condition, "results.csv"), stringsAsFactors = FALSE)
    }
    source <- source[source$model_id == "claude-sonnet-5.5", , drop = FALSE]
    failure <- main_failure_summary(main_mr_failure_rows(source), "model_id")
    metric <- main_metric_summary(source, "model_id")
    data.frame(Condition = condition,
               `Valid pairs` = tog_percent(1 - failure$protocol_failure_rate),
               `Protocol failure` = tog_percent(failure$protocol_failure_rate),
               `Valid flip` = tog_percent(failure$valid_action_flip_rate),
               `Conditional MR` = tog_percent(metric$mr_conditional), check.names = FALSE)
  })
  sonnet <- do.call(rbind, sonnet_chunks)
  tog_write_table(sonnet, "lllll", "Sonnet's pairwise failure decomposition. Valid pairs are original-transformed pairs with two valid responses. Conditional MR uses each condition's own valid subset.",
                  "tab:sonnet-failure", file.path(directory, "sonnet_failure.tex"))

  for (condition in c("invariance-hint", "strict-output")) {
    calibration <- read.csv(file.path("data/derived/ablation", condition, "calibration_contrasts_mr_all_case.csv"), stringsAsFactors = FALSE)
    mr <- read.csv(file.path("data/derived/ablation", condition, "contrasts_mr_all_case.csv"), stringsAsFactors = FALSE)
    label <- read.csv(file.path("data/derived/ablation", condition, "contrasts_label_agreement.csv"), stringsAsFactors = FALSE)
    parse <- read.csv(file.path("data/derived/ablation", condition, "contrasts_parse_failure.csv"), stringsAsFactors = FALSE)
    calibration <- calibration[match(mr$model_id, calibration$model_id), ]
    index <- match(mr$model_id, label$model_id)
    parse_index <- match(mr$model_id, parse$model_id)
    rows <- data.frame(
      Model = tog_model_label(mr$model_id),
      `Calibration MR` = tog_effect(calibration$estimate),
      `Full MR` = vapply(seq_len(nrow(mr)), function(i) tog_effect_cell(mr, i), character(1)),
      `Label effect` = vapply(index, function(i) tog_effect_cell(label, i, ci = FALSE), character(1)),
      `Parse-fail. effect` = vapply(parse_index, function(i) tog_effect_cell(parse, i, ci = FALSE), character(1)),
      check.names = FALSE
    )
    caption <- paste0("Calibration (60 states) and full-sample (600 states) paired effects in percentage points. ",
                      "Brackets show unadjusted 95% state-cluster bootstrap CIs for full-sample MR. ",
                      "Asterisks denote Holm-adjusted significance at the 0.05 level within the corresponding metric and condition.")
    name <- if (condition == "invariance-hint") "hint_effects" else "strict_effects"
    tog_write_table(rows, "lllll", caption, paste0("tab:", name), file.path(directory, paste0(name, ".tex")))
  }

  variance <- read.csv("data/derived/main_native/variance_components.csv", stringsAsFactors = FALSE)
  groups <- c("state_id:model_id", "state_id", "model_id", "Residual")
  outcome_labels <- c(label_agreement = "Label agreement", mr_all_case = "All-case MR", mr_consistent = "Conditional MR")
  rows <- do.call(rbind, lapply(names(outcome_labels), function(outcome) {
    x <- variance[variance$outcome == outcome, ]
    x <- x[match(groups, x$grp), ]
    other <- 100 - sum(x$percent)
    data.frame(Outcome = outcome_labels[[outcome]], `State x model` = sprintf("%.1f", x$percent[1L]),
               State = sprintf("%.1f", x$percent[2L]), Model = sprintf("%.1f", x$percent[3L]),
               `Other components` = sprintf("%.1f", other), Residual = sprintf("%.1f", x$percent[4L]),
               check.names = FALSE)
  }))
  tog_write_table(rows, "lrrrrr", "Variance-component percentages from the crossed random-effects models. Other components include representation, model-by-representation, and state-by-representation.",
                  "tab:variance", file.path(directory, "variance_components.tex"))
}
