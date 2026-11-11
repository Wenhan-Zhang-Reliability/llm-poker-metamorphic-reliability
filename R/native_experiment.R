build_native_matrix <- function(states, models, repeats = 2L) {
  if (!is.list(states) || !length(states)) stop("states must be a non-empty list.", call. = FALSE)
  model_ids <- as.character(models$model_id)
  if (!length(model_ids) || anyDuplicated(model_ids)) stop("models must contain unique model ids.", call. = FALSE)
  representations <- c("original", "suits", "chips")
  chunks <- vector("list", length(states) * length(representations))
  chunk_index <- 0L
  for (state in states) {
    for (representation in representations) {
      transformed <- pilot_representation(state, representation)
      rows <- expand.grid(model_id = model_ids, repeat_index = seq_len(repeats),
                          stringsAsFactors = FALSE)
      chunk_index <- chunk_index + 1L
      chunks[[chunk_index]] <- data.frame(
        request_id = sprintf("%s::native-%s::%s::r%02d", state$id, representation,
                             rows$model_id, rows$repeat_index),
        state_id = rep.int(state$id, nrow(rows)),
        model_id = rows$model_id,
        prompt_family = rep.int("pokerbench-native", nrow(rows)),
        representation = rep.int(representation, nrow(rows)),
        repeat_index = rows$repeat_index,
        prompt = rep.int(render_pokerbench_native_prompt(transformed), nrow(rows)),
        expected_label = rep.int(transformed$correct_decision, nrow(rows)),
        available_moves = rep.int(paste(transformed$available_moves, collapse = " | "), nrow(rows)),
        output_relation = rep.int(if (representation == "chips") "chips" else "identity", nrow(rows)),
        scale_factor = rep.int(if (representation == "chips") 2 else 1, nrow(rows)),
        suit_permutation = rep.int(if (representation == "suits") "c->d,d->h,h->s,s->c" else "", nrow(rows)),
        phase = rep.int(state$phase, nrow(rows)),
        evaluation_at = rep.int(as.character(state$evaluation_at), nrow(rows)),
        stringsAsFactors = FALSE
      )
    }
  }
  matrix <- do.call(rbind, chunks)
  rownames(matrix) <- NULL
  matrix
}
