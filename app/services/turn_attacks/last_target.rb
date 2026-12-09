module TurnAttacks
  # The creature a fighter struck last on this turn, chosen again when « Attaquer » opens for the next attack: a
  # player's, or an NPC's or an enemy's (its attacks counted on its turn, CreatureAttackCount)
  class LastTarget
    def initialize(attacker)
      @attacker = attacker
      @turn_by_turn = attacker.character.game_table.turn_by_turn
    end

    def id = last_attack&.event_params&.dig("target_token_id")

    # The name of the attack of an NPC or an enemy (« Lacération »), chosen again with its target
    def attack_name = last_attack&.event_params&.dig("attack")

    private

    def last_attack
      return @last_attack if defined?(@last_attack)
      return @last_attack = nil unless attacking_on_its_turn?

      lines = ChatMessage.where(game_table_id: @turn_by_turn.game_table_id, undone_at: nil)
      @last_attack = (@attacker.character.pc? ? player_attacks(lines) : creature_attacks(lines)).order(:id).last
    end

    def attacking_on_its_turn?
      @attacker.attacks_made.positive? && @turn_by_turn&.current_board_token_id == @attacker.id
    end

    def player_attacks(lines)
      lines.where(event_key: WeaponAttack::EVENT_KEYS.values)
           .where("event_params->>'attacker_token_id' = ?", @attacker.id.to_s)
           .where("event_params->>'round' = ?", @turn_by_turn.round.to_s)
    end

    # Its lines have no round: its attacks counted on this turn are its last ones
    def creature_attacks(lines)
      lines.where(event_key: DiceRolls::CreatureAttackRecorder::EVENT_KEYS.values)
           .where("event_params->>'creature_token_id' = ?", @attacker.id.to_s)
    end
  end
end
