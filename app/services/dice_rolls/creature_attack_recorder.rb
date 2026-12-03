module DiceRolls
  # An attack of an NPC or an enemy rolled from its quick sheet by the game master (decision of Anthony, 2 December:
  # « Toucher » and « Dégâts », two buttons, the damage only when the attack hits): rolled by the server (Roller),
  # written in the feed for the game master alone (game_master_only: they say what hits and how much). To hit, a d20
  # and the bonus of the attack; the damage, the dice of its text (CreatureDamage) and its kind as it is written.
  # Raises Roller::InvalidRoll for a damage without dice to roll
  class CreatureAttackRecorder
    PARTS = %w[hit damage].freeze

    # attack: a line of the attacks of the sheet of the token (name, to_hit, damage); part: "hit" or "damage"
    def initialize(token, attack, part, random: Random.new)
      @token = token
      @attack = attack
      @part = part
      @random = random
    end

    def call
      @part == "damage" ? record_damage : record_hit
    end

    private

    def record_hit
      result = Roller.new(count: 1, sides: 20, bonus: @attack["to_hit"].to_i, random: @random).call
      record(:creature_attack_rolled, result)
    end

    def record_damage
      dice = CreatureDamage.parse(@attack["damage"])
      raise Roller::InvalidRoll, "no dice in the damage: #{@attack['damage']}" unless dice

      result = Roller.new(count: dice.count, sides: dice.sides, bonus: dice.bonus, random: @random).call
      record(:creature_damage_rolled, result, damage_kind: dice.kind)
    end

    def record(event_key, result, **details)
      ChatMessage.record_event(@token.character.game_table, event_key, game_master_only: true,
                                                                       creature: @token.displayed_name,
                                                                       attack: @attack["name"].to_s,
                                                                       notation: result.notation, **details,
                                                                       **Animation.params(result))
    end
  end
end
