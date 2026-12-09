module TurnAttacks
  # The creature a player struck last on this turn, chosen again when « Attaquer » opens for the next attack
  class LastTarget
    def initialize(attacker)
      @attacker = attacker
      @turn_by_turn = attacker.character.game_table.turn_by_turn
    end

    def id
      return unless @attacker.attacks_made.positive? && @turn_by_turn&.current_board_token_id == @attacker.id

      last_attack&.event_params&.dig("target_token_id")
    end

    private

    def last_attack
      ChatMessage.where(game_table_id: @turn_by_turn.game_table_id, event_key: WeaponAttack::EVENT_KEYS.values)
                 .where("event_params->>'attacker_token_id' = ?", @attacker.id.to_s)
                 .where("event_params->>'round' = ?", @turn_by_turn.round.to_s)
                 .order(:id).last
    end
  end
end
