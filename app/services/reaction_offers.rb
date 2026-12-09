# The reaction offered to a player out of its turn, on a real trigger only (ReactionTriggers, decisions of Anthony,
# 4 and 9 December): the line that raised it (a hit, a damage dealt...) keeps whether it waits for the answer of the
# player (event_params reaction: awaited), was answered (cast) or let go (ignored). Offer opens it, the player's answer
# closes it; the window of the player is game_rooms/_reaction_prompt
module ReactionOffers
  AWAITED = "awaited".freeze
  CAST = "cast".freeze
  IGNORED = "ignored".freeze

  # Answers a line still awaited, under its lock (with CAST or IGNORED): false once answered, two clicks never answer
  # twice
  def self.close(line, answer)
    line.lock!
    return false unless line.event_params["reaction"] == AWAITED

    line.update!(event_params: line.event_params.merge("reaction" => answer))
  end

  # The key of the trigger the line raised (ReactionTriggers: « hit »), nil for another line
  def self.trigger_of(line)
    ReactionTriggers.raised_by(line)&.key
  end

  def self.awaited_lines(game_table)
    game_table.chat_messages.where(event_key: ReactionTriggers.event_keys)
              .where("event_params->>'reaction' = ?", AWAITED).order(:id)
  end

  # The creatures of the game master that may strike the character who plays, out of their reach this turn
  # (CreatureReachLeft): lines of the round, aimed at the token whose turn it is
  def self.creature_lines_awaited(game_table)
    creature_lines_of_the_turn(game_table).where("event_params->>'reaction' = ?", AWAITED)
  end

  # Answered or not: the damage of the hit that answered one is measured from the same cell (AttackRollsController)
  def self.creature_lines_of_the_turn(game_table)
    turn_by_turn = game_table.turn_by_turn
    return ChatMessage.none unless turn_by_turn&.running?

    game_table.chat_messages.where(event_key: CreatureReachLeft::EVENT_KEY)
              .where("event_params->>'round' = ?", turn_by_turn.round.to_s)
              .where("event_params->>'target_token_id' = ?", turn_by_turn.current_board_token_id.to_s).order(:id)
  end

  # The game master has yet to answer a creature this token walked away from: its turn waits (WaitsForAReaction)
  def self.awaited_against?(token)
    creature_lines_awaited(token.character.game_table).exists?(["event_params->>'target_token_id' = ?", token.id.to_s])
  end

  # The line of this creature, nil without
  def self.creature_line_for(token)
    creature_lines_awaited(token.character.game_table).where("event_params->>'creature_token_id' = ?", token.id.to_s)
                                                      .last
  end

  # Where its target is measured from: the line still awaited, or for a damage the one its hit answered this turn (the
  # damage of an attack of opportunity strikes where the hit did)
  def self.creature_line_measuring(token, damage:)
    lines = creature_lines_of_the_turn(token.character.game_table)
            .where("event_params->>'creature_token_id' = ?", token.id.to_s)
    lines.where("event_params->>'reaction' = ?", AWAITED).last ||
      (lines.where("event_params->>'reaction' = ?", CAST).last if damage)
  end

  # The line of a creature a player still answers: « En attente de la réaction de Mirelle » on its quick sheet
  def self.awaited_line_of_creature(token)
    awaited_lines(token.character.game_table).where("event_params->>'creature_token_id' = ?", token.id.to_s).last
  end

  # The line a player still answers, nil without: one aimed at a token of their character
  def self.awaited_line_for(participation)
    character = participation.character
    return unless character

    token_ids = BoardToken.where(character:).ids.map(&:to_s)
    return if token_ids.empty?

    awaited_lines(participation.game_table).where("event_params->>'target_token_id' IN (?)", token_ids).last
  end
end
