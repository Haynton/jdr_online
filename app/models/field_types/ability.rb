module FieldTypes
  # An ability: a score in its tile, with its modifier worked out by its rule (modifier, ModifierRules)
  class Ability < Base
    include NumberChecks

    KEY = "ability".freeze
    OWN_PARAMETERS = %w[min max modifier].freeze
    REQUIRED_PARAMETERS = %w[modifier].freeze

    def partial
      "character_sheets/fields/ability"
    end

    # In a plain form (the window of an NPC): a small tile, six on a line (decision of 30 November: the tiles of a
    # sheet took two rows of 150 px)
    def form_partial_for(_field)
      "character_sheets/fields/ability_field"
    end

    def summary_group(_field)
      :tiles
    end

    # The sentence of the rule of its modifier, nil for a rule the registry does not know
    def calculation_key(field)
      "sheet_templates.calculations.modifiers.#{field['modifier']}" if ModifierRules.find(field["modifier"])
    end

    # Its modifier, 0 while it has no score yet
    def roll_modifier(field, calculated)
      calculated[:modifiers][field["key"]].to_i
    end

    def rollable?
      true
    end

    def convert(typed_value, _field)
      integer_or_typed_value(typed_value)
    end

    def error_for(value, field, **)
      number_error(value, minimum: field["min"], maximum: field["max"], step: field["step"])
    end

    def summary_text(value, _field)
      delimited(value)
    end

    def minimum(field)
      field["min"]
    end
  end
end
