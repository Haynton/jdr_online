module GeneralActionEffects
  # Hit points given back to the fighter itself, rolled by the server (Second Wind: « heal »: { "dice": "1d10",
  # "plus_level": true }, the level its resource is read at, the level in its class). Kept on the line as a spell's
  # healing (healed), taken back by FeedUndos::Base#take_back_the_healed
  class Heal
    KEY = "heal".freeze
    PARAMETER = "heal".freeze

    def self.value_errors(value, _settings)
      valid = value.is_a?(Hash) && (value.keys - %w[dice plus_level]).empty? && CreatureDamage.parse(value["dice"]) &&
              [nil, true, false].include?(value["plus_level"])
      valid ? [] : [:invalid_general_action_heal]
    end

    def self.apply(token, action, resource, random: Random.new)
      character = token.character.lock!
      dice = CreatureDamage.parse(action.dig(PARAMETER, "dice"))
      level = action.dig(PARAMETER, "plus_level") ? resource&.level.to_i : 0
      roll = DiceRolls::Roller.new(count: dice.count, sides: dice.sides, bonus: dice.bonus + level, random:).call
      before = character.hit_points["current"]
      character.change_hit_points(roll.total)
      character.save!
      { "healed" => [{ "character_id" => character.id, "target" => character.name, "notation" => roll.notation,
                       "hit_points_healed" => character.hit_points["current"] - before }] }
    end

    def self.undo(_token, _params) = nil
  end
end
