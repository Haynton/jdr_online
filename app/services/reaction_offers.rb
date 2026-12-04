# The reaction offered to a player whose character a creature hits, out of its turn (decisions of Anthony,
# 4 December): the line of the hit (creature_attack_hit, DiceRolls::CreatureAttackRecorder) keeps whether it waits for
# the answer of the player (event_params reaction: awaited), was answered by a spell (cast) or let go (ignored). Offer
# opens it, Answer closes it; the window of the player is game_rooms/_reaction_prompt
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

  def self.awaited_lines(game_table)
    game_table.chat_messages.where(event_key: DiceRolls::CreatureAttackRecorder::EVENT_KEYS[:hit])
              .where("event_params->>'reaction' = ?", AWAITED).order(:id)
  end

  # The hit of a creature still answered by a player: « En attente de la réaction de Mirelle » on its quick sheet
  def self.awaited_line_of_creature(token)
    awaited_lines(token.character.game_table).where("event_params->>'creature_token_id' = ?", token.id.to_s).last
  end

  # The hit a player still answers, nil without: one aimed at a token of their character
  def self.awaited_line_for(participation)
    character = participation.character
    return unless character

    token_ids = BoardToken.where(character:).ids.map(&:to_s)
    return if token_ids.empty?

    awaited_lines(participation.game_table).where("event_params->>'target_token_id' IN (?)", token_ids).last
  end
end
