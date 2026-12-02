module DiceRolls
  class InitiativeModifier
    def initialize(rule)
      @rule = rule
    end

    # The value of the field the rule names, worked out like the sheet shows it (a calculated value, the modifier of
    # an ability, a number typed); 0 when the rule names none, or while it has no number yet
    def of(character)
      key = character.pc? ? @rule["modifier_from"] : @rule["npc_modifier_from"]
      return 0 if key.nil?

      calculated = character.computed_sheet_values
      value = calculated[:values].fetch(key) { calculated[:modifiers].fetch(key) { character.sheet.to_h[key] } }
      value.is_a?(Integer) ? value : 0
    end
  end
end
