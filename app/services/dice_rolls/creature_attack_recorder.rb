module DiceRolls
  # An attack of a creature rolled by the server for the game master: to hit against the armour class of its target,
  # its damage taken at once; a critical hit doubles the dice of the damage of the same attack that follows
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
      @choices = TurnAttacks::RollChoices.none
      @game_table = token.character.game_table
    end

    # The mode and the bonuses the game master chose for « Toucher », as a player does (TurnAttacks::RollChoices)
    def with_choices(choices) = tap { @choices = choices }

    def call
      @part == "damage" ? record_damage : record_hit
    end

    private

    def record_hit
      roll = to_hit_roll
      result = card_roll(roll)
      details = roll.params.except(:to_hit_roll).merge(notation: roll.d20.notation)
      armor_class = @target&.armor_class
      return record(:creature_attack_rolled, result, **details, **critical_params(result, :hit)) unless armor_class

      outcome = outcome_of(result, armor_class)
      record(EVENT_KEYS.fetch(outcome), result, **details, **critical_params(result, outcome),
             target: @target.token.numbered_name, target_token_id: @target.token.id, armor_class:)
    end

    # As a player's (TurnAttacks::ToHitRoll): the mode of the long range and of the conditions of the creature and of
    # its target, what the levels of its conditions take from its d20 (exhaustion), the choices of the game master
    def to_hit_roll
      modes = TurnAttacks::ConditionModes.new(@game_table).for(@token, @target&.token, distance: @target&.distance)
      penalty = TurnAttacks::ToHitPenalty.of(@token.conditions_holder)
      conditions = TurnAttacks::ToHitRoll::Conditions.new(modes:, penalty:)
      TurnAttacks::ToHitRoll.new(@game_table, @attack["to_hit"].to_i, @choices, random: @random, conditions:)
                            .call(@target&.status(@attack))
    end

    # The big die counts the die the game master added (Bénédiction +1d4) in its bonus and its total
    def card_roll(roll) = roll.d20.with(bonus: roll.d20.bonus + roll.bonus_die_total.to_i, total: roll.total)

    def critical_params(result, outcome)
      { critical: (true if outcome == :hit && critical?(result)) }.compact
    end

    # Its natural critical_hit, or a hit up close on a target its conditions make critical (unconscious)
    def critical?(result)
      return true if result.kept.first == @game_table.weapon_attack_rules["critical_hit"]

      @target.present? &&
        TurnAttacks::ConditionModes.new(@game_table).critical_up_close?(@target.token, @target.distance)
    end

    def outcome_of(result, armor_class)
      rules = @game_table.weapon_attack_rules
      natural = result.kept.first
      return :hit if natural == rules["critical_hit"]
      return :missed if natural == rules["critical_miss"]

      result.total >= armor_class ? :hit : :missed
    end

    def record_damage
      critical = after_a_critical_hit?
      roll = CreatureDamageRoll.new(@attack["damage"], critical:, random: @random)
      details = { critical: (true if critical) }.compact.merge(roll.line_params)
      token = wounded_target
      return record(DAMAGE_EVENT_KEYS[:rolled], roll.first, **details) unless token

      extra = roll.extra.map { |part| [part.result.total, damage_type_of(part.dice.kind)] }
      deal_damage(token, roll.first, details, extra)
    end

    # The last line of this creature still standing is a critical hit of this same attack, no damage rolled after it
    def after_a_critical_hit?
      last = @game_table.chat_messages.where(event_key: ATTACK_EVENT_KEYS, undone_at: nil)
                        .where("event_params ->> 'creature_token_id' = ?", @token.id.to_s).order(:id).last
      last.present? && last.event_key.in?(%w[creature_attack_rolled creature_attack_hit]) &&
        last.event_params["critical"] == true && last.event_params["attack"] == @attack["name"].to_s
    end

    def damage_type(damage_kind)
      return @attack["damage_type"] if @attack["damage_type"].present?

      damage_type_of(damage_kind)
    end

    def damage_type_of(damage_kind)
      field = @token.character.sheet_fields.find { |candidate| candidate["type"] == FieldTypes::Attacks::KEY }
      FieldTypes.of(field).damage_type_named(damage_kind, field) if field
    end

    def wounded_target
      @target.token if @target && TurnAttacks::DamageTaken.applies_to?(@target.token)
    end

    def deal_damage(token, result, details, extra)
      damage = TurnAttacks::DamageTaken.new(token, damage_type(CreatureDamage.parts(@attack["damage"]).first.kind))
      taken = damage.take(result.total, critical: details[:critical] == true, extra:)
      line = record(DAMAGE_EVENT_KEYS[:dealt], result,
                    **details, target: token.numbered_name, target_token_id: token.id, **taken)
      damage.record_death_saves
      line
    end

    # details may say the notation, the bonus and the total of several damages
    def record(event_key, result, **details)
      ChatMessage.record_event(@game_table, event_key, game_master_only: true,
                                                       creature: @token.displayed_name, creature_token_id: @token.id,
                                                       attack: @attack["name"].to_s,
                                                       notation: result.notation, **Animation.params(result),
                                                       **details)
    end
  end
end
