module CharacterSheets
  # When a character at 0 hit points may roll its death saving throw: during the turns, once on its own turn (its
  # line of the feed keeps the round, DeathSaveEvents); outside the turns, or out of the order, when its player wants
  class DeathSaveTurn
    def initialize(character)
      @character = character
      @turn_by_turn = character.game_table.turn_by_turn
    end

    def allowed?
      return true unless in_the_turns?

      its_turn? && !rolled_this_turn?
    end

    # « Lancer le jet » on the card of its turn (game_rooms/player_turn_card/_foot_down), once
    def offered?
      @character.dying? && allowed?
    end

    # The round its roll is kept with, during the turns
    def round
      @turn_by_turn.round if in_the_turns?
    end

    def its_turn?
      @character.board_tokens.any? { |token| token.id == @turn_by_turn&.current_board_token_id }
    end

    private

    def in_the_turns?
      @turn_by_turn&.running? && @character.board_tokens.any? { |token| !token.turn_position.nil? }
    end

    def rolled_this_turn?
      ChatMessage.where(game_table_id: @character.game_table_id, undone_at: nil,
                        event_key: DeathSaveEvents::OUTCOME_EVENTS.values.map(&:to_s))
                 .where("event_params->>'character_id' = ?", @character.id.to_s)
                 .exists?(["event_params->>'round' = ?", @turn_by_turn.round.to_s])
    end
  end
end
