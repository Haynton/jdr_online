# « Tour suivant » of the game master and « Fin de tour » of a player (TurnByTurns::NextTurn): the turn moves on from
# the fighter the page showed. A player rolled for on the way (a reinforcement still awaited) has their window to roll
# closed, and the game master sees their roll a moment, like the others. The game master's strip is sent again; the
# players get their row once and only the cards that change (TurnByTurns::StripSender#to_players_on_a_new_turn). The
# keys of the fighters rolled for, for the strip of the game master. What is drawn is kept (@strips_sent): the answer
# shows it to the person who passed the turn (ShowsCombatStrip)
module PassesTheTurn
  private

  def pass_the_turn(from:)
    previous = @game_table.turn_by_turn&.current_board_token
    next_turn = TurnByTurns::NextTurn.new(@game_table)
    forgetting_the_trail { next_turn.call(from:) }
    rolled = next_turn.rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
    TurnByTurns::InitiativePromptsSender.new(@game_table).call if rolled.present?
    @strips_sent = TurnByTurns::StripSender.new(@game_table)
    @strips_sent.to_game_master(rolled: rolled.presence)
    @strips_sent.to_players_on_a_new_turn(previous:, rolled_characters: next_turn.rolled_characters)
    send_the_ended_conditions(next_turn)
    rolled
  end

  # The trail of the last walk of the fighter whose turn starts (TurnByTurn forgets it), gone from the board of the
  # game master
  def forgetting_the_trail
    walked_ids = BoardToken.where(game_map_id: @game_table.board_game_map_id).where.not(last_walk: nil).pluck(:id)
    yield
    return unless walked_ids.include?(@game_table.turn_by_turn&.reload&.current_board_token_id)

    BoardTokensSender.new(@game_table).send_game_master_tokens
  end

  # A player's character whose condition ended as its turn started (Reckless Attack): its values, to the whole table
  def send_the_ended_conditions(next_turn)
    next_turn.characters_with_ended_conditions.select(&:pc?).each do |character|
      CharacterValuesSender.new(character).to_the_table
    end
  end
end
