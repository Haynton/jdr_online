module DiceRolls
  # An attack of an NPC or an enemy rolled from its quick sheet by the game master (decision of Anthony, 2 December:
  # « Toucher » and « Dégâts », two buttons, the damage only when the attack hits): rolled by the server (Roller),
  # written in the feed for the game master alone (game_master_only: they say what hits and how much). To hit, a d20
  # and the bonus of the attack; the damage, the dice of its text (CreatureDamage) and its kind as it is written.
  # With a target chosen before (TurnAttacks::CreatureTargets, decision of 4 December), the d20 is compared to its
  # armour class like a player's attack (TurnAttacks::WeaponAttack: always a hit on critical_hit, never on
  # critical_miss): « touche » or « rate ». A target without armour class: the roll alone, as before. A target at
  # long range (TurnAttacks::CreatureReach, decision of Anthony, 5 December): the d20 in the mode the template gives a
  # long range (weapon_attacks.long_range_mode: disadvantage), as for a player.
  # Raises Roller::InvalidRoll for a damage without dice to roll
  class CreatureAttackRecorder
    PARTS = %w[hit damage].freeze
    # The line of the feed of each outcome against a target, written once
    EVENT_KEYS = { hit: "creature_attack_hit", missed: "creature_attack_missed" }.freeze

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
      result = Roller.new(count: 1, sides: 20, bonus: @attack["to_hit"].to_i, mode: to_hit_mode, random: @random).call
      armor_class = @target&.armor_class
      return record(:creature_attack_rolled, result) unless armor_class

      token = @target.token
      record(EVENT_KEYS.fetch(outcome_of(result, armor_class)), result,
             target: token.numbered_name, target_token_id: token.id, armor_class:, creature_token_id: @token.id)
    end

    def to_hit_mode
      return unless @target&.status(@attack) == :long

      long_range_mode = @game_table.weapon_attack_rules["long_range_mode"]
      Array(@game_table.dice_rolls["modes"]).find { |mode| mode["key"] == long_range_mode }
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

      result = Roller.new(count: dice.count, sides: dice.sides, bonus: dice.bonus, random: @random).call
      record(:creature_damage_rolled, result, damage_kind: dice.kind)
    end

    def record(event_key, result, **details)
      ChatMessage.record_event(@game_table, event_key, game_master_only: true,
                                                       creature: @token.displayed_name,
                                                       attack: @attack["name"].to_s,
                                                       notation: result.notation, **details,
                                                       **Animation.params(result))
    end
  end
end
