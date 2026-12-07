module SheetTemplates
  # The rules of a condition about its source and its levels (Anthony's bug 11 of 6 December), checked with the rest of
  # the condition by ConditionsCheck: has_source and unseen, true or nothing; attacking_when (its attack modes only
  # while its source is in sight, or against another target than its source), on a condition that has a source; per
  # level (d20_penalty, speed_penalty: numbers from 0), on a condition that has levels. How it holds a fighter in place:
  # stops_movement (its speed 0, true or nothing), left_by_moving_for (the part of its speed a move spends to leave it,
  # above 0 up to 1: prone, half)
  class ConditionRulesCheck
    PER_LEVEL_PARAMETERS = %w[d20_penalty speed_penalty].freeze

    def initialize(condition, name)
      @condition = condition
      @name = name
    end

    def errors
      flag_errors + attacking_when_errors + per_level_errors + movement_errors
    end

    private

    def flag_errors
      return [] if @condition.values_at("has_source", "unseen").all? { |flag| [nil, true].include?(flag) }

      [[:invalid_condition_flags, { condition: @name }]]
    end

    def attacking_when_errors
      modes = @condition["attack_modes"]
      return [] unless modes.is_a?(Hash) && modes.key?("attacking_when")
      return [] if ConditionsCheck::ATTACKING_WHENS.include?(modes["attacking_when"]) && @condition["has_source"]

      [[:invalid_condition_attacking_when, { condition: @name }]]
    end

    def movement_errors
      stops, part = @condition.values_at("stops_movement", "left_by_moving_for")
      return [] if [nil, true].include?(stops) && (part.nil? || (part.is_a?(Numeric) && part.positive? && part <= 1))

      [[:invalid_condition_movement, { condition: @name }]]
    end

    def per_level_errors
      per_level = @condition["per_level"]
      return [] if per_level.nil? || valid_per_level?(per_level)

      [[:invalid_condition_per_level, { condition: @name }]]
    end

    def valid_per_level?(per_level)
      per_level.is_a?(Hash) && per_level.any? && (per_level.keys - PER_LEVEL_PARAMETERS).empty? &&
        per_level.values.all? { |value| value.is_a?(Numeric) && !value.negative? } && @condition["levels"].present?
    end
  end
end
