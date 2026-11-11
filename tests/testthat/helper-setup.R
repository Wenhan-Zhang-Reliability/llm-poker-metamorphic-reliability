project_root <- getwd()
while (!file.exists(file.path(project_root, "DESCRIPTION")) && dirname(project_root) != project_root) {
  project_root <- dirname(project_root)
}
if (!file.exists(file.path(project_root, "DESCRIPTION"))) {
  stop("Cannot locate project root containing DESCRIPTION.")
}
setwd(project_root)
for (file in list.files(file.path(project_root, "R"), pattern = "[.]R$", full.names = TRUE)) {
  source(file)
}

make_fixture_state <- function() {
  new_poker_state(
    id = "fixture-0001", phase = "postflop", hero_position = "IP",
    hero_holding = c("Ah", "Kd"), board = c("Qs", "7h", "2d", "Jc"),
    preflop_action = "HJ/2.0bb/BB/call",
    postflop_action = "OOP_CHECK/IP_BET_5/OOP_CALL",
    evaluation_at = "Turn", aggressor_position = "IP",
    available_moves = c("Check", "Bet 20"), pot_size = 32,
    correct_decision = "Bet 20"
  )
}
