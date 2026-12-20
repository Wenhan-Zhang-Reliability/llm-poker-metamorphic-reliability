ist_colors <- function() {
  c(blue = "#0072B2", sky = "#56B4E9", green = "#009E73", orange = "#E69F00",
    vermillion = "#D55E00", purple = "#CC79A7", grey = "#6B7280", light = "#EAF2F8",
    dark = "#1F2937", pale_green = "#E6F4EF", pale_orange = "#FFF3D6", pale_red = "#FBE9E4")
}

ist_model_label <- function(x) {
  map <- c(
    "qwen25-3b" = "Qwen2.5-3B", "gemma2-2b" = "Gemma2-2B",
    "deepseek-flash" = "DS V4.1 Flash", "deepseek-v4-pro" = "DS V4 Pro",
    "kimi-for-coding" = "Kimi K2.8", "k3.1-pro" = "K3.1 Pro",
    "gpt-6-luna" = "GPT-6 Luna", "gpt-6-sol" = "GPT-6 Sol",
    "claude-haiku-5.5" = "Claude Haiku 5.5", "claude-sonnet-5.5" = "Claude Sonnet 5.5",
    "qwen25-0.5b" = "Qwen2.5-0.5B", "qwen25-1.5b" = "Qwen2.5-1.5B"
  )
  unname(ifelse(x %in% names(map), map[x], x))
}

ist_render <- function(name, width, height, draw, abstract = FALSE) {
  pdf_path <- if (abstract) file.path("paper/ist", paste0(name, ".pdf")) else
    file.path("paper/ist/figures", paste0(name, ".pdf"))
  png_path <- if (abstract) file.path("paper/ist", paste0(name, ".png")) else
    file.path("paper/ist/preview/figures", paste0(name, ".png"))
  grDevices::cairo_pdf(pdf_path, width = width, height = height, family = "sans", pointsize = 10)
  draw()
  grDevices::dev.off()
  grDevices::png(png_path, width = width * 300, height = height * 300, res = 300,
                 type = "cairo", bg = "white")
  draw()
  grDevices::dev.off()
  invisible(c(pdf = pdf_path, png = png_path))
}

ist_box <- function(x, y, w, h, text, fill, border = "#4B5563", cex = 0.85, col = "#1F2937") {
  grid::grid.rect(x = x, y = y, width = w, height = h,
                  gp = grid::gpar(fill = fill, col = border, lwd = 1.2))
  grid::grid.text(text, x = x, y = y, gp = grid::gpar(col = col, cex = cex, lineheight = 1.15))
}

ist_grid_arrow <- function(x0, y0, x1, y1, col = "#4B5563", lty = 1) {
  grid::grid.lines(x = c(x0, x1), y = c(y0, y1),
                   arrow = grid::arrow(length = grid::unit(0.12, "inches")),
                   gp = grid::gpar(col = col, lwd = 1.4, lty = lty))
}

ist_fig1 <- function() {
  draw <- function() {
    c <- ist_colors()
    grid::grid.newpage()
    grid::grid.text("State-paired metamorphic evaluation", x = 0.04, y = 0.965, just = "left",
                    gp = grid::gpar(fontface = "bold", fontsize = 17, col = c["dark"]))
    grid::grid.text("Exact game-semantic oracles; no subjective judge or solver required", x = 0.04, y = 0.925,
                    just = "left", gp = grid::gpar(fontsize = 10, col = c["grey"]))
    ist_box(0.18, 0.745, 0.28, 0.23,
            "PAIRED INPUTS\nOriginal state + exact transforms\nsuits | chips | action order | JSON\nUnchanged-input repeat baseline",
            c["light"], cex = 0.9)
    ist_box(0.50, 0.745, 0.25, 0.23,
            "DISCRETE PARSER\nExact legal-action matching\n8-decimal normalization\ntolerance = 1e-8\nNo fuzzy imputation",
            c["pale_green"], cex = 0.9)
    ist_box(0.82, 0.745, 0.28, 0.23,
            "EXCLUSIVE OUTCOMES\nConsistent\nValid action flip\nProtocol failure\n\nA(Tx) = G[A(x)]",
            c["pale_orange"], cex = 0.9)
    ist_grid_arrow(0.32, 0.745, 0.37, 0.745)
    ist_grid_arrow(0.63, 0.745, 0.67, 0.745)
    grid::grid.text("Operational diagnostic triage: resolve each gate before interpreting downstream scores",
                    x = 0.04, y = 0.545, just = "left",
                    gp = grid::gpar(fontface = "bold", fontsize = 12, col = c["dark"]))
    xs <- seq(0.10, 0.90, by = 0.20)
    texts <- c(
      "1  EXECUTION VALIDITY\nOne legal action?\nNo: protocol repair\nYes: continue",
      "2  REPEATABILITY\nStable R(orig)?\nNo: stochastic gate\nYes: continue",
      "3  FAILURE TYPE\nProtocol or valid flip?\nMatch intervention\nto mechanism",
      "4  MENU DEGENERACY\nCollapsed legal menu?\nYes: contraction flag\nNo: continue",
      "5  LABEL COMPETENCE\nAdequate agreement?\nNo: policy review\nYes: interpret jointly"
    )
    fills <- rep(c["light"], 5)
    for (i in seq_along(xs)) ist_box(xs[i], 0.35, 0.175, 0.22, texts[i], fills[i], cex = 0.72)
    for (i in 1:4) ist_grid_arrow(xs[i] + 0.088, 0.35, xs[i + 1] - 0.092, 0.35)
    grid::grid.text("Conflict path: invalid output -> Stage 1 | unstable repeat -> Stage 2 | valid flip -> Stage 3 | constant menu -> Stage 4",
                    x = 0.5, y = 0.17, gp = grid::gpar(fontsize = 9, col = c["vermillion"]))
    grid::grid.text("Only after these gates does reference-label agreement measure competence rather than a testing artifact.",
                    x = 0.5, y = 0.105, gp = grid::gpar(fontsize = 9, col = c["grey"]))
  }
  ist_render("fig1_framework_triage", 13, 8, draw)
}

ist_main_plot_data <- function() {
  x <- read.csv("data/derived/revision/main_metrics_with_ci.csv", stringsAsFactors = FALSE)
  x <- x[x$representation == "pooled", , drop = FALSE]
  metrics <- unique(x[c("model_id", "metric", "estimate", "ci_lower", "ci_upper", "n", "n_transformed", "n_valid")])
  get <- function(model, metric, field) metrics[[field]][metrics$model_id == model & metrics$metric == metric][1L]
  models <- unique(metrics$model_id)
  data.frame(
    model_id = models,
    label = vapply(models, get, numeric(1), metric = "label_agreement", field = "estimate"),
    label_lo = vapply(models, get, numeric(1), metric = "label_agreement", field = "ci_lower"),
    label_hi = vapply(models, get, numeric(1), metric = "label_agreement", field = "ci_upper"),
    mr = vapply(models, get, numeric(1), metric = "mr_all_case", field = "estimate"),
    mr_lo = vapply(models, get, numeric(1), metric = "mr_all_case", field = "ci_lower"),
    mr_hi = vapply(models, get, numeric(1), metric = "mr_all_case", field = "ci_upper"),
    cond = vapply(models, get, numeric(1), metric = "mr_conditional", field = "estimate"),
    valid = vapply(models, get, numeric(1), metric = "mr_all_case", field = "n_valid") /
      vapply(models, get, numeric(1), metric = "mr_all_case", field = "n_transformed"),
    stringsAsFactors = FALSE
  )
}

ist_fig2 <- function() {
  z <- ist_main_plot_data()
  draw <- function() {
    c <- ist_colors()
    par(mar = c(5.2, 5.2, 3.5, 1.4), mgp = c(3.0, 0.7, 0), las = 1, family = "sans")
    plot(NA, xlim = c(0.24, 0.74), ylim = c(0.52, 1.035), xlab = "PokerBench label agreement",
         ylab = "All-case metamorphic consistency", main = "Construct separation across ten decision configurations",
         cex.main = 1.25, cex.lab = 1.05, axes = FALSE)
    axis(1, at = seq(0.25, 0.70, 0.05), labels = paste0(seq(25, 70, 5), "%"))
    axis(2, at = seq(0.55, 1.00, 0.05), labels = paste0(seq(55, 100, 5), "%"))
    box(col = "#AAB2BD")
    grid(col = "#E5E7EB", lty = 1)
    for (i in seq_len(nrow(z))) {
      segments(z$label_lo[i], z$mr[i], z$label_hi[i], z$mr[i], col = "#94A3B8", lwd = 1.3)
      segments(z$label[i], z$mr_lo[i], z$label[i], z$mr_hi[i], col = "#94A3B8", lwd = 1.3)
    }
    cols <- rep(c["blue"], nrow(z))
    cols[z$model_id == "qwen25-3b"] <- c["green"]
    cols[z$model_id == "claude-sonnet-5.5"] <- c["vermillion"]
    points(z$label, z$mr, pch = 19, cex = 1.35, col = cols)
    pos <- c(3, 3, 4, 4, 4, 4, 4, 4, 4, 1)
    names(pos) <- z$model_id
    pos["claude-haiku-5.5"] <- 3
    pos["k3.1-pro"] <- 1
    for (i in seq_len(nrow(z))) {
      text(z$label[i], z$mr[i], labels = ist_model_label(z$model_id[i]),
           pos = pos[z$model_id[i]], offset = 0.48, cex = 0.74, col = c["dark"])
    }
    sonnet <- which(z$model_id == "claude-sonnet-5.5")
    points(z$label[sonnet], z$cond[sonnet], pch = 1, cex = 1.8, lwd = 2, col = c["vermillion"])
    arrows(z$label[sonnet] + 0.004, z$mr[sonnet] + 0.015,
           z$label[sonnet] + 0.004, z$cond[sonnet] - 0.015,
           lty = 2, lwd = 1.5, length = 0.08, col = c["vermillion"])
    text(0.485, 0.755, sprintf("Protocol Failure Trap\n%.1f%% all-case -> %.1f%% conditional",
                              100 * z$mr[sonnet], 100 * z$cond[sonnet]),
         pos = 4, cex = 0.83, col = c["vermillion"])
    qwen <- which(z$model_id == "qwen25-3b")
    text(0.252, 0.895, sprintf("Policy Contraction\n%.1f%% MR / %.1f%% label\n1,009/1,009 bet-or-raise lock-in",
                              100 * z$mr[qwen], 100 * z$label[qwen]),
         pos = 4, cex = 0.85, col = c["green"])
    legend("bottomright", legend = c("Point estimate with 95% state-cluster CI", "Conditional MR (Sonnet)"),
           pch = c(19, 1), col = c(c["blue"], c["vermillion"]), bty = "n", cex = 0.78)
  }
  ist_render("fig2_mr_label_ci", 11, 8, draw)
}

ist_failure_data <- function() {
  z <- ist_main_plot_data()
  z$consistent <- z$mr
  z$protocol <- 1 - z$valid
  z$flip <- pmax(0, 1 - z$consistent - z$protocol)
  z[order(z$mr, decreasing = TRUE), ]
}

ist_fig3 <- function() {
  z <- ist_failure_data()
  glm <- read.csv("data/derived/revision/failure_glm_decomposed.csv", stringsAsFactors = FALSE)
  glm <- glm[!glm$extended & glm$cluster_type == "state" &
               glm$outcome %in% c("protocol_failure", "valid_action_flip") &
               glm$term %in% c("legal_action_count", "evaluation_atPreflop", "evaluation_atTurn",
                               "evaluation_atRiver", "representationchips"), ]
  terms <- c("legal_action_count", "evaluation_atPreflop", "evaluation_atTurn", "evaluation_atRiver", "representationchips")
  labels <- c("Legal-action count", "Preflop vs. Flop", "Turn vs. Flop", "River vs. Flop", "Chips vs. Suits")
  draw <- function() {
    c <- ist_colors()
    layout(matrix(1:2, nrow = 1), widths = c(1.15, 1))
    par(mar = c(4.5, 7.5, 3.5, 1), mgp = c(2.6, 0.6, 0), las = 1, family = "sans")
    y <- seq_len(nrow(z))
    plot(NA, xlim = c(0, 1), ylim = c(0.4, nrow(z) + 1.6), axes = FALSE,
         xlab = "Share of transformed pairs", ylab = "", main = "A  Mutually exclusive outcomes", cex.main = 1.15)
    axis(1, at = seq(0, 1, 0.2), labels = paste0(seq(0, 100, 20), "%"))
    axis(2, at = y, labels = ist_model_label(z$model_id), tick = FALSE, cex.axis = 0.78)
    for (i in y) {
      rect(0, i - 0.34, z$consistent[i], i + 0.34, col = c["blue"], border = NA)
      rect(z$consistent[i], i - 0.34, z$consistent[i] + z$flip[i], i + 0.34, col = c["orange"], border = NA)
      rect(z$consistent[i] + z$flip[i], i - 0.34, 1, i + 0.34, col = c["vermillion"], border = NA)
    }
    legend(x = 0, y = nrow(z) + 1.25, horiz = TRUE, bty = "n",
           legend = c("Consistent", "Valid action flip", "Protocol failure"),
           fill = c(c["blue"], c["orange"], c["vermillion"]), cex = 0.76)
    par(mar = c(4.5, 7.5, 3.5, 1.2), mgp = c(2.6, 0.6, 0))
    yy <- seq_along(terms)
    plot(NA, xlim = c(0.42, 6.2), ylim = c(0.0, 6.4), log = "x", axes = FALSE,
         xlab = "Odds ratio (log scale)", ylab = "", main = "B  State-clustered logistic drivers", cex.main = 1.15)
    axis(1, at = c(0.5, 0.75, 1, 1.5, 2, 3, 5), labels = c("0.5", "0.75", "1", "1.5", "2", "3", "5"))
    axis(2, at = yy, labels = labels, tick = FALSE, cex.axis = 0.82)
    abline(v = 1, lty = 3, col = c["grey"])
    for (i in yy) {
      for (j in 1:2) {
        outcome <- c("protocol_failure", "valid_action_flip")[j]
        g <- glm[glm$term == terms[i] & glm$outcome == outcome, ]
        ypos <- i + c(0.15, -0.15)[j]
        segments(g$or_ci_lower, ypos, g$or_ci_upper, ypos, lwd = 2,
                 col = c(c["vermillion"], c["blue"])[j])
        points(g$odds_ratio, ypos, pch = c(17, 19)[j], cex = 1.25,
               col = c(c["vermillion"], c["blue"])[j])
        label_y <- if (terms[i] == "representationchips" && outcome == "valid_action_flip") ypos - 0.28 else ypos + 0.20
        text(g$odds_ratio, label_y, sprintf("%.2f", g$odds_ratio), cex = 0.72,
             col = c(c["vermillion"], c["blue"])[j])
      }
    }
    text(1.70, 2.45, "Preflop: opposite signs", pos = 4, cex = 0.78, col = c["dark"])
    legend(x = 0.45, y = 0.55, horiz = TRUE, bty = "n",
           legend = c("Protocol failure", "Valid action flip"), pch = c(17, 19),
           col = c(c["vermillion"], c["blue"]), cex = 0.76)
  }
  ist_render("fig3_failure_and_state_drivers", 14, 8.2, draw)
}

ist_fig4 <- function() {
  hint <- read.csv("data/derived/revision/hint_contrasts_aligned.csv", stringsAsFactors = FALSE)
  strict <- read.csv("data/derived/revision/strict_contrasts_aligned.csv", stringsAsFactors = FALSE)
  hint <- hint[hint$metric == "mr_all_case", ]
  strict <- strict[strict$metric == "mr_all_case", ]
  hint$condition <- "invariance-hint"
  strict$condition <- "strict-output"
  effects <- rbind(hint, strict)
  q <- read.csv("data/derived/revision/intervention_valid_quadrants.csv", stringsAsFactors = FALSE)
  q <- q[q$condition == "strict-output" & q$model_id == "claude-sonnet-5.5", ]
  models <- ist_main_plot_data()$model_id
  draw <- function() {
    c <- ist_colors()
    layout(matrix(1:2, nrow = 1), widths = c(1.45, 1))
    par(mar = c(4.8, 8.5, 3.5, 1), mgp = c(2.8, 0.65, 0), las = 1, family = "sans")
    y <- seq_along(models)
    plot(NA, xlim = c(-0.14, 0.28), ylim = c(0.2, length(models) + 1.55), axes = FALSE,
         xlab = "Delta all-case MR (percentage points)", ylab = "", main = "A  Prompt-contract interventions", cex.main = 1.15)
    axis(1, at = seq(-0.10, 0.25, 0.05), labels = paste0(seq(-10, 25, 5)))
    axis(2, at = y, labels = ist_model_label(models), tick = FALSE, cex.axis = 0.78)
    abline(v = 0, lty = 3, col = c["grey"])
    deferred <- c("deepseek-flash", "deepseek-v4-pro", "kimi-for-coding", "gpt-6-luna", "gpt-6-sol")
    for (i in seq_along(models)) {
      for (j in 1:2) {
        condition <- c("invariance-hint", "strict-output")[j]
        e <- effects[effects$model_id == models[i] & effects$condition == condition, ]
        ypos <- i + c(0.16, -0.16)[j]
        segments(e$ci_lower, ypos, e$ci_upper, ypos, lwd = 1.8,
                 col = c(c["sky"], c["purple"])[j])
        points(e$estimate, ypos, pch = if (models[i] %in% deferred && condition == "strict-output") 17 else 19,
               cex = 1.2, col = c(c["sky"], c["purple"])[j])
      }
    }
    legend(x = -0.13, y = length(models) + 1.25, bty = "n", ncol = 2,
           legend = c("Invariance hint", "Strict output", "Same-window (circle)", "Deferred strict (triangle)"),
           col = c(c["sky"], c["purple"], c["grey"], c["grey"]), pch = c(15, 15, 19, 17), cex = 0.66)
    text(-0.135, length(models) + 0.38,
         "Deferred GPT effects are cross-occasion contrasts; see serving-drift triangulation.",
         pos = 4, cex = 0.75, col = c["vermillion"])
    par(mar = c(4.8, 6.5, 3.5, 1), mgp = c(2.8, 0.65, 0))
    levels <- c("both_valid", "rescued_by_treatment", "lost_by_treatment", "neither_valid")
    labels <- c("Both valid", "Rescued", "Lost", "Neither valid")
    counts <- q$n[match(levels, q$quadrant)]
    bp <- barplot(counts, names.arg = labels, ylim = c(0, 1700), col = c(c["blue"], c["green"], c["orange"], c["grey"]),
                  border = NA, ylab = "MR pairs", main = "B  Sonnet strict-output quadrants", cex.main = 1.15, cex.names = 0.82)
    text(bp, counts + 55, labels = counts, cex = 0.9)
    both <- q[q$quadrant == "both_valid", ]
    rescued <- q[q$quadrant == "rescued_by_treatment", ]
    text(bp[1], 850, sprintf("%.2f%%\n-> %.2f%%\n%.2f pp (NS)",
                            100 * both$baseline_conditional_mr, 100 * both$treatment_conditional_mr,
                            100 * both$conditional_mr), cex = 0.72, col = "white")
    text(bp[2], 400, sprintf("%.2f%%\ncond. MR", 100 * rescued$treatment_conditional_mr), cex = 0.72, col = "white")
    mtext("Marginal conditional MR: -2.81 pp; common-valid change is not significant", side = 1, line = 3.7, cex = 0.78)
  }
  ist_render("fig4_interventions_and_sonnet_quadrants", 14, 8.2, draw)
}

ist_fig5 <- function() {
  drift <- read.csv("data/derived/revision/serving_drift_audit.csv", stringsAsFactors = FALSE)
  tri <- read.csv("data/derived/revision/cross_occasion_drift_triangulation.csv", stringsAsFactors = FALSE)
  specs <- data.frame(
    condition = c("blind-native", "blind-native", "blind-native", "invariance-hint", "strict-output"),
    subset = c("cal_60", "noncal_early", "noncal_late", "noncal_540", "noncal_540"),
    label = c("Oct 26\ncalibration", "Oct 26-Nov 2\nearly", "Nov 2\nlate", "Nov 3\nhint", "Nov 3\nstrict"),
    stringsAsFactors = FALSE
  )
  k <- merge(specs, drift[drift$model_id == "k3.1-pro", ], by = c("condition", "subset"), sort = FALSE)
  k <- k[match(paste(specs$condition, specs$subset), paste(k$condition, k$subset)), ]
  z <- tri[tri$metric == "mr_all_case" & tri$representation == "pooled_suits_chips", ]
  occasions <- c("oct_blind_native", "dec_blind_native_2b", "strict_output")
  models <- ist_sensitivity_models()
  draw <- function() {
    c <- ist_colors()
    layout(matrix(c(1, 0, 2), nrow = 1), widths = c(1, 0.22, 1.15))
    par(mar = c(6.0, 4.8, 3.5, 4.8), mgp = c(2.8, 0.65, 0), las = 1, family = "sans")
    x <- seq_len(nrow(k))
    plot(x, k$reasoning_median, type = "b", pch = 19, lwd = 2, cex = 1.2, col = c["blue"],
         ylim = c(0, 620), axes = FALSE, xlab = "", ylab = "Median reasoning tokens",
         main = "A  K3.1 Pro within-week serving drift", cex.main = 1.12)
    axis(2)
    axis(1, at = x, labels = k$label, tick = FALSE, cex.axis = 0.72, padj = 0.5)
    text(x, k$reasoning_median + 35, labels = round(k$reasoning_median), cex = 0.78, col = c["blue"])
    par(new = TRUE)
    plot(x, k$mr_all_case, type = "b", pch = 17, lwd = 2, lty = 2, cex = 1.2, col = c["vermillion"],
         ylim = c(0.65, 0.92), axes = FALSE, xlab = "", ylab = "")
    axis(4, at = seq(0.65, 0.90, 0.05), labels = paste0(seq(65, 90, 5), "%"))
    mtext("All-case MR", side = 4, line = 3.0, col = c["vermillion"], las = 0, cex = 0.9)
    legend("bottomleft", legend = c("Reasoning median", "All-case MR"), pch = c(19, 17),
           col = c(c["blue"], c["vermillion"]), lty = c(1, 2), bty = "n", cex = 0.8)
    par(mar = c(5.0, 4.8, 3.5, 7.5), mgp = c(2.8, 0.65, 0))
    plot(NA, xlim = c(0.85, 3.25), ylim = c(0.70, 1.01), axes = FALSE,
         xlab = "", ylab = "Pooled all-case MR", main = "B  Matched-120-state triangulation", cex.main = 1.12)
    axis(1, at = 1:3, labels = c("Oct\nblind", "Dec 20\nblind", "Strict\noutput"), tick = FALSE, cex.axis = 0.8)
    axis(2, at = seq(0.70, 1.00, 0.05), labels = paste0(seq(70, 100, 5), "%"))
    grid(col = "#E5E7EB")
    palette <- c(c["green"], c["orange"], c["sky"], c["purple"], c["vermillion"])
    for (i in seq_along(models)) {
      values <- vapply(occasions, function(o) z$estimate[z$model_id == models[i] & z$occasion == o], numeric(1))
      lines(1:3, values, type = "b", pch = if (models[i] == "gpt-6-sol") 19 else 1,
            lwd = if (models[i] == "gpt-6-sol") 2.8 else 1.5, cex = 1.1, col = palette[i])
      text(3.05, values[3], ist_model_label(models[i]), pos = 4, xpd = TRUE, cex = 0.72, col = palette[i])
    }
    mtext("Pooled MR uses two primary transforms in Oct/strict and four suit/chip transforms in Dec 2B.",
          side = 1, line = 3.6, cex = 0.72)
  }
  ist_render("fig5_serving_drift", 14, 8.2, draw)
}

ist_fig6 <- function() {
  s <- read.csv("data/derived/revision/sensitivity/summary_by_model_representation.csv", stringsAsFactors = FALSE)
  models <- ist_sensitivity_models()
  reps <- c("suits_swap", "suits_cycle3", "chips_half", "chips_ten", "action_order_rev")
  rows <- expand.grid(model_id = models, representation = reps, stringsAsFactors = FALSE)
  rows <- rows[order(match(rows$model_id, models), match(rows$representation, reps)), ]
  get <- function(model, rep, metric, field = "estimate") {
    s[[field]][s$model_id == model & s$representation == rep & s$metric == metric][1L]
  }
  rows$consistent <- mapply(get, rows$model_id, rows$representation, metric = "mr_all_case")
  rows$protocol <- mapply(get, rows$model_id, rows$representation, metric = "protocol_failure")
  rows$flip <- mapply(get, rows$model_id, rows$representation, metric = "valid_action_flip")
  rows$conditional <- mapply(get, rows$model_id, rows$representation, metric = "mr_consistent")
  draw <- function() {
    c <- ist_colors()
    par(mar = c(5.2, 14.0, 3.5, 1.2), mgp = c(3.0, 0.65, 0), las = 1, family = "sans")
    y <- seq_len(nrow(rows))
    labels <- paste(ist_model_label(rows$model_id), rows$representation, sep = " | ")
    plot(NA, xlim = c(0, 1), ylim = c(0, nrow(rows) + 2), axes = FALSE,
         xlab = "Share of transformed pairs", ylab = "", main = "Multi-transformation failure decomposition (120 states)", cex.main = 1.2)
    axis(1, at = seq(0, 1, 0.2), labels = paste0(seq(0, 100, 20), "%"))
    axis(2, at = y, labels = labels, tick = FALSE, cex.axis = 0.62)
    for (i in y) {
      rect(0, i - 0.34, rows$consistent[i], i + 0.34, col = c["blue"], border = NA)
      rect(rows$consistent[i], i - 0.34, rows$consistent[i] + rows$flip[i], i + 0.34,
           col = c["orange"], border = NA)
      rect(rows$consistent[i] + rows$flip[i], i - 0.34, 1, i + 0.34, col = c["vermillion"], border = NA)
    }
    for (i in seq_along(models)) {
      index <- which(rows$model_id == models[i])
      if (i < length(models)) abline(h = max(index) + 0.5, col = "#CBD5E1", lwd = 1)
    }
    action <- which(rows$representation == "action_order_rev")
    points(rep(0.99, length(action)), action, pch = 1, cex = 1.3, lwd = 1.5, col = c["dark"])
    legend(x = 0, y = nrow(rows) + 1.35, horiz = TRUE, bty = "n",
           legend = c("Consistent", "Valid action flip", "Protocol failure"),
           fill = c(c["blue"], c["orange"], c["vermillion"]), cex = 0.72)
    points(0.72, nrow(rows) + 1.35, pch = 1, cex = 1.1, lwd = 1.2, col = "#111111")
    text(0.72, nrow(rows) + 1.35, "action_order_rev", pos = 4, cex = 0.72, col = "#111111")
    mtext("Gemma action order: 54.17% protocol failure but 90.00% conditional MR; Qwen and DS Pro failures are pure valid flips.",
          side = 1, line = 4.0, cex = 0.75)
  }
  ist_render("fig6_sensitivity_multitransform", 13, 10, draw)
}

ist_graphical_abstract <- function() {
  draw <- function() {
    c <- ist_colors()
    grid::grid.newpage()
    grid::grid.rect(gp = grid::gpar(fill = "#F8FAFC", col = NA))
    grid::grid.text("Metamorphic Reliability Testing of LLM Decision Agents", x = 0.04, y = 0.92,
                    just = "left", gp = grid::gpar(fontsize = 23, fontface = "bold", col = c["dark"]))
    grid::grid.text("157,200 state-paired decisions | exact algebraic oracles | discrete legal-action parser",
                    x = 0.04, y = 0.855, just = "left", gp = grid::gpar(fontsize = 13, col = c["blue"]))
    modes <- c("PROTOCOL FAILURE\nInvalid or ambiguous output", "VALID ACTION FLIP\nLegal but inconsistent action",
               "POLICY CONTRACTION\nHigh MR, degenerate menu", "SERVING DRIFT\nTime-varying hosted behavior")
    fills <- c(c["pale_red"], c["pale_orange"], c["pale_green"], c["light"])
    xs <- c(0.14, 0.38, 0.62, 0.86)
    for (i in 1:4) ist_box(xs[i], 0.665, 0.21, 0.18, modes[i], fills[i], cex = 0.86)
    grid::grid.text("Four orthogonal failure modes", x = 0.04, y = 0.79, just = "left",
                    gp = grid::gpar(fontsize = 12, fontface = "bold", col = c["dark"]))
    stages <- c("1  VALIDITY\nExecutable?", "2  REPEATABILITY\nStable baseline?", "3  FAILURE TYPE\nProtocol or flip?",
                "4  MENU CHECK\nDegenerate policy?", "5  COMPETENCE\nReference agreement?")
    xs <- seq(0.10, 0.90, by = 0.20)
    for (i in 1:5) ist_box(xs[i], 0.34, 0.17, 0.16, stages[i], c["light"], cex = 0.77)
    for (i in 1:4) ist_grid_arrow(xs[i] + 0.085, 0.34, xs[i + 1] - 0.09, 0.34)
    grid::grid.text("Five-stage operational triage", x = 0.04, y = 0.48, just = "left",
                    gp = grid::gpar(fontsize = 12, fontface = "bold", col = c["dark"]))
    grid::grid.text("Separate reliability from reference-label competence; diagnose the mechanism before selecting an intervention.",
                    x = 0.5, y = 0.13, gp = grid::gpar(fontsize = 12, col = c["dark"]))
  }
  ist_render("graphical_abstract", 13.333, 7.5, draw, abstract = TRUE)
}

ist_build_figures <- function() {
  dir.create("paper/ist/figures", recursive = TRUE, showWarnings = FALSE)
  dir.create("paper/ist/preview/figures", recursive = TRUE, showWarnings = FALSE)
  outputs <- c(ist_fig1(), ist_fig2(), ist_fig3(), ist_fig4(), ist_fig5(), ist_fig6(), ist_graphical_abstract())
  unname(outputs)
}
