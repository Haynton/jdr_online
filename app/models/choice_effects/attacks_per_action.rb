module ChoiceEffects
  # How many attacks the action « Attaquer » of a player's character makes, at each level of its class (20 numbers,
  # SRD 5.2.1: the Extra Attack of the fighter, the barbarian, the paladin...). Read by CharacterSheets::AttacksPerAction
  class AttacksPerAction < Base
    KEY = "attacks_per_action".freeze

    def value_errors(value, **)
      return [] if valid?(value)

      [[:unknown_effect_value, { effect: KEY, value: value.to_s.truncate(60) }]]
    end

    # « 2 au niveau 5, 3 au niveau 11 »
    def facts(value, _fields_by_key)
      return [] unless valid?(value)

      steps = value.each_with_index.filter_map do |count, index|
        I18n.t("game_tables.choice_summaries.attacks_per_action_step", count:, level: index + 1) if
          index.positive? && count != value[index - 1]
      end
      steps.empty? ? [] : [[fact_label(:attacks_per_action), steps.to_sentence]]
    end

    private

    def valid?(value)
      Spellcasting.level_table?(value) && value.all?(&:positive?)
    end
  end
end
