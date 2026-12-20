test_that("response-cluster robust covariance is finite and estimable", {
  set.seed(1)
  cluster <- rep(letters[1:20], each = 2)
  x <- rnorm(40)
  y <- rbinom(40, 1, 0.5)
  fit <- glm(y ~ x, family = binomial())
  vcov <- cluster_robust_vcov(fit, cluster)
  expect_equal(dim(vcov), c(2L, 2L))
  expect_true(all(is.finite(vcov)))
  expect_true(all(diag(vcov) >= 0))
})

test_that("binomial cluster sandwich uses working weights and y-minus-mu scores", {
  set.seed(42)
  x <- rep(c(-1, 0, 1), each = 8)
  y <- c(rep(c(0, 0, 1, 0), 2), rep(c(0, 1, 1, 0), 2), rep(c(1, 1, 0, 1), 2))
  fit <- glm(y ~ x, family = binomial())
  cluster <- rep(letters[1:6], each = 4)
  mu <- fitted(fit)
  scores <- (y - mu) * model.matrix(fit)
  estimable <- names(coef(fit))[!is.na(coef(fit))]
  score_sums <- rowsum(scores[, estimable, drop = FALSE], cluster, reorder = FALSE)
  meat <- crossprod(score_sums)
  bread <- summary(fit)$cov.unscaled
  g <- nlevels(factor(cluster))
  n <- nrow(scores)
  p <- length(estimable)
  correction <- (g / (g - 1)) * ((n - 1) / (n - p))
  expected <- correction * bread %*% meat %*% bread
  expect_equal(cluster_robust_vcov(fit, cluster), expected, tolerance = 1e-10)
})
