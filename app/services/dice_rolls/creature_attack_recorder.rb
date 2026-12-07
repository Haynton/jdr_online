module DiceRolls
  # An attack of an NPC or an enemy rolled from its quick sheet by the game master (decision of Anthony, 2 December:
  # « Toucher » and « Dégâts », two buttons, the damage only when the attack hits): rolled by the server (Roller),
  # written in the feed for the game master alone (game_master_only: they say what hits and how much). To hit, a d20 and
  # the bonus of the attack; the damage, the dice of its text (CreatureDamage) and its kind as it is written. With a
  # target chosen before (TurnAttacks::CreatureTargets, decision of 4 December), the d20 is compared to its armour class
  # like a player's attack (TurnAttacks::WeaponAttack: always a hit on critical_hit, never on critical_miss): « touche »
  # or « rate ». A target without armour class: the roll alone, as before. The d20 takes the mode the template gives a
  # long range (TurnAttacks::CreatureReach, decision of Anthony, 5 December: disadvantage) and those of the conditions
  # of the creature and of its target (TurnAttacks::ConditionModes, Anthony's bug 11 of 6 December), as for a player,
  # less what the levels of its conditions take (exhaustion). The damage against a target that has hit points is taken
  # from them at once (TurnAttacks::DamageTaken, decision of Anthony, 5 December), its own line (creature_damage_dealt)
  # keeping what it took, for the game master to give it back from the feed. A critical hit (critical_hit, or up close
  # on a target its conditions make it critical, decision of Anthony, 7 December) is kept on its line (critical), and
  # the damage of the same creature that follows it rolls its dice twice. Raises Roller::InvalidRoll for a damage
  # without dice to roll
  class CreatureAttackRecorder
    PARTS = %w[hit damage].freeze
    # The line of the feed of each outcome against a target, written once
    EVENT_KEYS = { hit: "creature_attack_hit", missed: "creature_attack_missed" }.freeze
    # The lines of a damage: rolled alone, or taken from the hit points of its target
    DAMAGE_EVENT_KEYS = { rolled: "creature_damage_rolled", dealt: "creature_damage_dealt" }.freeze
    # The lines of a creature that a damage follows: its last one says whether it is critical
    ATTACK_EVENT_KEYS = (%w[creature_attack_rolled] + EVENT_KEYS.values + DAMAGE_EVENT_KEYS.values).freeze

    # attack: a line of the attacks of the sheet of the token (name, to_hit, damage); part: "hit" or "damage"; target:
    # a TurnAttacks::CreatureTargets::Target, or nil
    def initialize(token, attack, part, target: nil, random: Random.new)
      @token = token
      @attack = attack
      @part = part
      @target = target
      @random = random
      @game_table = token.character.game_table
    end

    def call
      @part == "damage" ? record_damage : record_hit
    end

    private

    def record_hit
      status = @target&.status(@attack)
      mode = to_hit_mode.for(status)
      result = Roller.new(count: 1, sides: 20, bonus: @attack["to_hit"].to_i - penalty.value, mode:,
                          random: @random).call
      armor_class = @target&.armor_class
      details = mode_params(mode, status)
      return record(:creature_attack_rolled, result, **details, **critical_params(result, :hit)) unless armor_class

      outcome = outcome_of(result, armor_class)
      record(EVENT_KEYS.fetch(outcome), result, **details, **critical_params(result, outcome),
             target: @target.token.numbered_name, target_token_id: @target.token.id, armor_class:)
    end

    def critical_params(result, outcome)
      { critical: (true if outcome == :hit && critical?(result)) }.compact
    end

    # Its natural critical_hit, or a hit up close on a target its conditions make critical (unconscious)
    def critical?(result)
      return true if result.kept.first == @game_table.weapon_attack_rules["critical_hit"]

      @target.present? &&
        TurnAttacks::ConditionModes.new(@game_table).critical_up_close?(@target.token, @target.distance)
    end

    # The mode of its d20 and the conditions that gave it and that took from it, kept on the line
    def mode_params(mode, status)
      { mode: mode&.dig("label"), mode_conditions: to_hit_mode.conditions_for(status).presence,
        **penalty.params }.compact
    end

    # What the levels of its conditions take from its d20 (exhaustion)
    def penalty
      @penalty ||= TurnAttacks::ToHitPenalty.of(@token.conditions_holder)
    end

    # The mode of the long range (status :long) and of the conditions of the creature and of its target
    def to_hit_mode
      @to_hit_mode ||= TurnAttacks::ToHitMode.new(
        @game_table, nil, TurnAttacks::ConditionModes.new(@game_table).for(@token, @target&.token,
                                                                           distance: @target&.distance)
      )
    end

    def outcome_of(result, armor_class)
      rules = @game_table.weapon_attack_rules
      natural = result.kept.first
      return :hit if natural == rules["critical_hit"]
      return :missed if natural == rules["critical_miss"]

      result.total >= armor_class ? :hit : :missed
    end

    def record_damage
      dice = CreatureDamage.parse(@attack["damage"])
      raise Roller::InvalidRoll, "no dice in the damage: #{@attack['damage']}" unless dice

      critical = after_a_critical_hit?
      result = Roller.new(count: dice.count * (critical ? 2 : 1), sides: dice.sides, bonus: dice.bonus,
                          random: @random).call
      token = wounded_target
      details = { damage_kind: dice.kind, critical: (true if critical) }.compact
      return record(DAMAGE_EVENT_KEYS[:rolled], result, **details) unless token

      deal_damage(token, result, details)
    end

    # The last line of this creature still standing is a critical hit: no damage rolled after it yet
    def after_a_critical_hit?
      last = @game_table.chat_messages.where(event_key: ATTACK_EVENT_KEYS, undone_at: nil)
                        .where("event_params ->> 'creature_token_id' = ?", @token.id.to_s).order(:id).last
      last.present? && last.event_key.in?(%w[creature_attack_rolled creature_attack_hit]) &&
        last.event_params["critical"] == true
    end

    def damage_type(damage_kind)
      return @attack["damage_type"] if @attack["damage_type"].present?

      field = @token.character.sheet_fields.find { |candidate| candidate["type"] == FieldTypes::Attacks::KEY }
      FieldTypes.of(field).damage_type_named(damage_kind, field) if field
    end

    def wounded_target
      @target.token if @target && TurnAttacks::DamageTaken.applies_to?(@target.token)
    end

    def deal_damage(token, result, details)
      damage = TurnAttacks::DamageTaken.new(token, damage_type(details[:damage_kind]))
      taken = damage.take(result.total, critical: details[:critical] == true)
      line = record(DAMAGE_EVENT_KEYS[:dealt], result,
                    **details, target: token.numbered_name, target_token_id: token.id, **taken)
      damage.record_death_saves
      line
    end

    def record(event_key, result, **details)
      ChatMessage.record_event(@game_table, event_key, game_master_only: true,
                                                       creature: @token.displayed_name, creature_token_id: @token.id,
                                                       attack: @attack["name"].to_s,
                                                       notation: result.notation, **details,
                                                       **Animation.params(result))
    end
  end
end
