.libPaths(c(file.path(getwd(), "Rlibs"), .libPaths()))
for (file in list.files("R", pattern = "[.]R$", full.names = TRUE)) source(file)

results <- utils::read.csv("data/derived/pilot/results.csv", stringsAsFactors = FALSE)
pieces <- lapply(split(seq_len(nrow(results)), paste(results$state_id, results$model_id,
                                                    results$repeat_index, sep = "\r")), function(indices) {
  original <- indices[results$representation[indices] == "original"]
  if (!length(original)) return(NULL)
  baseline <- as.numeric(results$label_agreement[original[1L]])
  transformed <- indices[results$representation[indices] != "original"]
  if (!length(transformed)) return(NULL)
  data.frame(
    state_id = results$state_id[transformed],
    model_id = results$model_id[transformed],
    representation = results$representation[transformed],
    delta = as.numeric(results$label_agreement[transformed]) - baseline,
    stringsAsFactors = FALSE
  )
})
paired <- do.call(rbind, pieces)
groups <- unique(paired[c("model_id", "representation")])
keys <- do.call(paste, c(paired[c("model_id", "representation")], sep = "\r"))
group_keys <- do.call(paste, c(groups, sep = "\r"))
clusters <- unique(paired$state_id)
by_cluster <- split(seq_len(nrow(paired)), paired$state_id)
set.seed(20261020)
boot <- matrix(NA_real_, 1000L, nrow(groups), dimnames = list(NULL, group_keys))
for (b in seq_len(1000L)) {
  draw <- sample(clusters, length(clusters), replace = TRUE)
  indices <- unlist(by_cluster[draw], use.names = FALSE)
  boot[b, ] <- as.numeric(tapply(paired$delta[indices], factor(keys[indices], levels = group_keys), mean))
}
estimate <- as.numeric(tapply(paired$delta, factor(keys, levels = group_keys), mean))
se <- apply(boot, 2L, stats::sd, na.rm = TRUE)
ci <- apply(boot, 2L, stats::quantile, probs = c(0.025, 0.975), na.rm = TRUE, names = FALSE)
out <- data.frame(
  groups,
  estimate = estimate,
  bootstrap_se = se,
  ci_lower = ci[1L, ],
  ci_upper = ci[2L, ],
  n_states_2_repeats_for_se_025 = ceiling(200 * (se / 0.025)^2),
  n_states_2_repeats_for_se_020 = ceiling(200 * (se / 0.020)^2),
  stringsAsFactors = FALSE
)
out <- out[order(out$model_id, out$representation), ]
write_csv_return(out, "data/derived/pilot/paired_delta_bootstrap_and_sample_size.csv")
print(out, row.names = FALSE)
