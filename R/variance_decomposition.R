fit_variance_decomposition <- function(results, outcome = c("label_agreement", "mr_consistent", "mr_all_case"),
                                       max_eval = 100000L) {
  outcome <- match.arg(outcome)
  data <- results
  if (outcome %in% c("mr_consistent", "mr_all_case")) {
    data <- data[data$representation != "original", , drop = FALSE]
  }
  values <- as.numeric(data[[outcome]])
  keep <- is.finite(values)
  data <- data[keep, , drop = FALSE]
  data$outcome <- values[keep]
  if (!nrow(data)) stop("No complete observations for variance decomposition.", call. = FALSE)
  random_terms <- c(
    "(1 | state_id)", "(1 | model_id)", "(1 | representation)",
    "(1 | state_id:model_id)", "(1 | model_id:representation)",
    "(1 | state_id:representation)"
  )
  term_map <- c(
    state_id = "(1 | state_id)",
    model_id = "(1 | model_id)",
    representation = "(1 | representation)",
    `state_id:model_id` = "(1 | state_id:model_id)",
    `model_id:representation` = "(1 | model_id:representation)",
    `state_id:representation` = "(1 | state_id:representation)"
  )
  fit_terms <- function(terms) {
    formula <- stats::as.formula(paste("outcome ~ 1 +", paste(terms, collapse = " + ")))
    lme4::lmer(
      formula, data = data, REML = TRUE,
      control = lme4::lmerControl(optimizer = "bobyqa", calc.derivs = FALSE,
                                  optCtrl = list(maxfun = max_eval))
    )
  }
  fit <- fit_terms(random_terms)
  components <- as.data.frame(lme4::VarCorr(fit))
  components <- components[, c("grp", "var1", "var2", "vcov", "sdcor")]
  zero_groups <- components$grp[components$grp != "Residual" & components$vcov <= .Machine$double.eps]
  removable <- names(term_map)[names(term_map) %in% zero_groups]
  if (lme4::isSingular(fit) && length(removable)) {
    random_terms <- setdiff(random_terms, unname(term_map[removable]))
    fit <- fit_terms(random_terms)
    components <- as.data.frame(lme4::VarCorr(fit))
    components <- components[, c("grp", "var1", "var2", "vcov", "sdcor")]
  }
  if (!"Residual" %in% components$grp) {
    residual <- data.frame(grp = "Residual", var1 = NA_character_, var2 = NA_character_,
                           vcov = attr(lme4::VarCorr(fit), "sc")^2,
                           sdcor = attr(lme4::VarCorr(fit), "sc"))
    components <- rbind(components, residual)
  }
  components$percent <- 100 * components$vcov / sum(components$vcov)
  components$outcome <- outcome
  components$n <- nrow(data)
  components$n_states <- length(unique(data$state_id))
  components$n_models <- length(unique(data$model_id))
  components$n_representations <- length(unique(data$representation))
  components$singular <- lme4::isSingular(fit)
  components$formula <- paste("outcome ~ 1 +", paste(random_terms, collapse = " + "))
  components[, c("outcome", "grp", "var1", "var2", "vcov", "sdcor", "percent",
                 "n", "n_states", "n_models", "n_representations", "singular", "formula")]
}
