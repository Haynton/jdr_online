module SheetTemplates
  # The conditions of the template (character_fields.conditions, decision of 26 November: declared by the game, never
  # written in the code), when it declares them: a list where each condition has a key (unique), a label, a short rule
  # (description, shown when hovering it in the game room) and, for a condition that adds up like exhaustion, its
  # number of levels. The same list serves the characters of the players and the NPCs. attack_modes: the modes of the
  # dice of the template it gives the attacks (TurnAttacks::ConditionModes, Anthony's bug 11 of 6 December);
  # taken_with_feature, the key of the feature that lets a character take it with an attack (Reckless Attack,
  # TurnAttacks::TakenConditions); ends_at_turn_start, true when it ends as the turn of its fighter starts. The rules
  # of its source and of its levels: ConditionRulesCheck
  class ConditionsCheck < Check
    PARAMETERS = %w[key label description levels attack_modes taken_with_feature ends_at_turn_start has_source unseen
                    per_level stops_movement left_by_moving_for].freeze
    ATTACK_MODE_PARAMETERS = %w[attacking attacking_ability attacked attacked_from_afar attacking_when
                                critical_up_close].freeze
    # Read by TurnAttacks::ConditionModes, only on a condition that names its source (has_source)
    ATTACKING_WHENS = %w[source_in_sight target_is_not_source].freeze
    DESCRIPTION_MAX_LENGTH = 500
    LEVELS = (2..20)

    def call
      conditions = @sheet_template.character_fields.to_h["conditions"]
      return [] if conditions.nil?
      return [[:invalid_conditions, {}]] unless conditions.is_a?(Array) && conditions.all?(Hash)

      conditions.flat_map { |condition| condition_errors(condition) } + duplicate_errors(conditions)
    end

    private

    def condition_errors(condition)
      unknown_parameter_errors(condition) + key_errors(condition) + label_errors(condition) +
        description_errors(condition) + levels_errors(condition) + attack_modes_errors(condition) +
        turn_errors(condition) + ConditionRulesCheck.new(condition, condition_name(condition)).errors
    end

    def unknown_parameter_errors(condition)
      (condition.keys - PARAMETERS).map do |parameter|
        [:unknown_condition_parameter, { condition: condition_name(condition), parameter: parameter }]
      end
    end

    def key_errors(condition)
      return [] if valid_key?(condition["key"])

      [[:invalid_condition_key, { key: condition["key"].to_s }]]
    end

    def label_errors(condition)
      return [] if valid_label?(condition["label"])

      [[:invalid_condition_label, { key: condition["key"].to_s, count: LABEL_MAX_LENGTH }]]
    end

    def description_errors(condition)
      description = condition["description"]
      return [] if description.nil?
      return [] if description.is_a?(String) && description.length <= DESCRIPTION_MAX_LENGTH

      [[:invalid_condition_description, { condition: condition_name(condition), count: DESCRIPTION_MAX_LENGTH }]]
    end

    def levels_errors(condition)
      levels = condition["levels"]
      return [] if levels.nil? || (levels.is_a?(Integer) && LEVELS.cover?(levels))

      [[:invalid_condition_levels, { condition: condition_name(condition), min: LEVELS.min, max: LEVELS.max }]]
    end

    def attack_modes_errors(condition)
      modes = condition["attack_modes"]
      return [] if modes.nil? || valid_attack_modes?(modes)

      [[:invalid_condition_attack_modes, { condition: condition_name(condition) }]]
    end

    def turn_errors(condition)
      feature, ends = condition.values_at("taken_with_feature", "ends_at_turn_start")
      return [] if (feature.nil? || (feature.is_a?(String) && feature.present?)) && [nil, true].include?(ends)

      [[:invalid_condition_turn_rules, { condition: condition_name(condition) }]]
    end

    # Modes of the dice of the template, and an ability of the sheet for the attacks it is limited to
    def valid_attack_modes?(modes)
      return false unless modes.is_a?(Hash) && modes.any? && (modes.keys - ATTACK_MODE_PARAMETERS).empty?

      ability, critical = modes.values_at("attacking_ability", "critical_up_close")
      modes.except("attacking_ability", "attacking_when", "critical_up_close").values.all? do |key|
        dice_mode_keys.include?(key)
      end && (ability.nil? || keys_of_type(character_fields, "ability").include?(ability)) &&
        [nil, true].include?(critical)
    end

    def dice_mode_keys
      Array(@sheet_template.character_fields.to_h.dig("dice_rolls", "modes")).filter_map do |mode|
        mode["key"] if mode.is_a?(Hash)
      end
    end

    def duplicate_errors(conditions)
      keys = conditions.pluck("key").compact
      keys.select { |key| keys.count(key) > 1 }.uniq.map { |key| [:duplicate_condition, { key: key }] }
    end

    # Its label as the game master wrote it, else its key
    def condition_name(condition)
      condition["label"].presence || condition["key"].to_s
    end
  end
end
