module ChoiceEffects
  # The hit points a spell cast with a slot gives back in more to each target (SRD 5.2.1, Disciple of Life of the Life
  # domain: 2 plus the level of the slot): { "bonus" => 2, "per_slot_level" => 1 }. Read by TurnSpells::Healing
  class SpellHealingBonus < Base
    KEY = "spell_healing_bonus".freeze
    PARTS = %w[bonus per_slot_level].freeze

    def value_errors(value, **)
      return [] if valid?(value)

      [[:unknown_effect_value, { effect: KEY, value: value.to_s.truncate(60) }]]
    end

    # « 2 + le niveau de l'emplacement »
    def facts(value, _fields_by_key)
      return [] unless valid?(value)

      text = I18n.t("game_tables.choice_summaries.spell_healing_bonus_value", bonus: value["bonus"],
                                                                              count: value["per_slot_level"])
      [[fact_label(:spell_healing_bonus), text]]
    end

    # What it adds to the healing of a spell cast with a slot of slot_level, 0 without a slot
    def bonus(value, slot_level)
      return 0 unless valid?(value) && slot_level.to_i.positive?

      value["bonus"] + (value["per_slot_level"] * slot_level.to_i)
    end

    private

    def valid?(value)
      value.is_a?(Hash) && value.keys.sort == PARTS &&
        value.values.all? { |number| number.is_a?(Integer) && number.between?(0, 99) }
    end
  end
end
