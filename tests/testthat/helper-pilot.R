make_pilot_state <- function(id, phase, evaluation, decision) {
  board <- switch(evaluation,
    Flop = c("Qs", "7h", "2d"),
    Turn = c("Qs", "7h", "2d", "Jc"),
    River = c("Qs", "7h", "2d", "Jc", "9s"),
    character()
  )
  new_poker_state(
    id = id, phase = phase, hero_position = "IP",
    hero_holding = c("Ah", "Kd"), board = board,
    preflop_action = "HJ/2.0bb/BB/call",
    postflop_action = if (phase == "postflop") "OOP_CHECK/IP_BET_5" else NA_character_,
    evaluation_at = evaluation,
    aggressor_position = if (phase == "postflop") "IP" else NA_character_,
    available_moves = c("Fold", "Call", "Check", "Bet 20", "Raise 40"),
    pot_size = 32, correct_decision = decision
  )
}

make_pilot_state_set <- function(n_preflop = 80L, n_postflop = 240L) {
  decisions <- c("Fold", "Call", "Check", "Bet 20")
  preflop <- lapply(seq_len(n_preflop), function(i) {
    make_pilot_state(sprintf("sim-preflop-%04d", i), "preflop", "Preflop",
                     decisions[(i - 1L) %% length(decisions) + 1L])
  })
  streets <- c("Flop", "Turn", "River")
  postflop <- lapply(seq_len(n_postflop), function(i) {
    make_pilot_state(sprintf("sim-postflop-%04d", i), "postflop",
                     streets[(i - 1L) %% length(streets) + 1L],
                     decisions[(i - 1L) %% length(decisions) + 1L])
  })
  list(preflop = preflop, postflop = postflop)
}
