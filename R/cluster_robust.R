cluster_robust_vcov <- function(fit, cluster) {
  if (length(cluster) != nrow(stats::model.matrix(fit))) stop("Invalid cluster vector.", call. = FALSE)
  cluster <- droplevels(factor(cluster))
  scores <- (fit$weights * stats::residuals(fit, type = "working")) * stats::model.matrix(fit)
  estimable <- names(fit$coefficients)[!is.na(fit$coefficients)]
  scores <- scores[, estimable, drop = FALSE]
  score_sums <- rowsum(scores, cluster, reorder = FALSE)
  bread <- summary(fit)$cov.unscaled
  meat <- crossprod(score_sums)
  g <- nlevels(cluster)
  n <- nrow(scores)
  p <- ncol(scores)
  correction <- (g / (g - 1)) * ((n - 1) / (n - p))
  correction * bread %*% meat %*% bread
}
