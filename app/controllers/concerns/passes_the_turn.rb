# « Tour suivant » of the game master and « Fin de tour » of a player (TurnByTurns::NextTurn): the turn moves on from
# the fighter the page showed. A player rolled for on the way (a reinforcement still awaited) has their window to roll
# closed, and the game master sees their roll a moment, like the others; every strip is sent again. The keys of the
# fighters rolled for, for the strip of the game master. The strips drawn are kept (@strips_sent): the answer shows
# the one drawn for the person who passed the turn (ShowsCombatStrip)
module PassesTheTurn
  private

  def pass_the_turn(from:)
    next_turn = TurnByTurns::NextTurn.new(@game_table)
    next_turn.call(from:)
    rolled = next_turn.rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
    TurnByTurns::InitiativePromptsSender.new(@game_table).call if rolled.present?
    @strips_sent = TurnByTurns::StripSender.new(@game_table)
    @strips_sent.to_game_master(rolled: rolled.presence)
    @strips_sent.to_players
    send_the_ended_conditions(next_turn)
    rolled
  end

  # A player's character whose condition ended as its turn started (Reckless Attack): its values, to the whole table
  def send_the_ended_conditions(next_turn)
    next_turn.characters_with_ended_conditions.select(&:pc?).each do |character|
      CharacterValuesSender.new(character).to_the_table
    end
  end
end
