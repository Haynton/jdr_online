module ChoiceEffects
  # What a class asks and gives a character that multiclasses into it (decision of 28 November, SRD 5.2.1): requires,
  # the abilities whose score must reach minimum (13), all of them or one of them (any: the fighter, Strength or
  # Dexterity), for the new class and for each class it has already; training, the part of the training of the class
  # it gains (its weapons and armour); caster_level_divisor, how its levels count toward the spell slots of a character
  # with several classes that cast spells (1: all of them, 2: half, rounded up; none: its own slots, kept apart, the
  # pact slots); skill_choices, how many skills it picks (count), among the skills its class offers (from_class) or
  # among every skill. Read by CharacterSheets::MulticlassOptions and CharacterSheets::ClassLevels;
  # nothing in the summary of the choices (the rule is optional, off by default)
  class Multiclass < Base
    KEY = "multiclass".freeze
    TARGET_TYPE = "ability".freeze
    PARAMETERS = %w[requires training skill_choices caster_level_divisor].freeze
    REQUIRES_PARAMETERS = %w[abilities any minimum].freeze

    def target_keys(value)
      Array(value.to_h.dig("requires", "abilities"))
    end

    def value_errors(value, **)
      return [] if valid?(value)

      [[:unknown_effect_value, { effect: KEY, value: value.to_s.truncate(60) }]]
    end

    private

    def valid?(value)
      value.is_a?(Hash) && (value.keys - PARAMETERS).empty? && valid_requires?(value["requires"]) &&
        (value["training"].nil? || (value["training"].is_a?(Array) && value["training"].all?(String))) &&
        valid_skill_choices?(value["skill_choices"]) && valid_divisor?(value["caster_level_divisor"])
    end

    def valid_requires?(requires)
      requires.is_a?(Hash) && (requires.keys - REQUIRES_PARAMETERS).empty? && requires["abilities"].is_a?(Array) &&
        requires["abilities"].any? && requires["minimum"].is_a?(Integer) && [nil, true, false].include?(requires["any"])
    end

    def valid_divisor?(divisor)
      divisor.nil? || (divisor.is_a?(Integer) && divisor.positive?)
    end

    def valid_skill_choices?(choices)
      return true if choices.nil?

      choices.is_a?(Hash) && (choices.keys - %w[count from_class]).empty? && choices["count"].is_a?(Integer) &&
        choices["count"].positive? && [nil, true, false].include?(choices["from_class"])
    end
  end
end
