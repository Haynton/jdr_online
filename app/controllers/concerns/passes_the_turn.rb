# « Tour suivant » of the game master and « Fin de tour » of a player (TurnByTurns::NextTurn): the turn moves on from
# the fighter the page showed. A player rolled for on the way (a reinforcement still awaited) has their window to roll
# closed, and the game master sees their roll a moment, like the others; every strip is sent again. The keys of the
# fighters rolled for, for the strip of the game master
module PassesTheTurn
  private

  def pass_the_turn(from:)
    next_turn = TurnByTurns::NextTurn.new(@game_table)
    next_turn.call(from:)
    rolled = next_turn.rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
    TurnByTurns::InitiativePromptsSender.new(@game_table).call if rolled.present?
    strips = TurnByTurns::StripSender.new(@game_table)
    strips.to_game_master(rolled: rolled.presence)
    strips.to_players
    rolled
  end
end
