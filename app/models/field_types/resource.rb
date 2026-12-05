module FieldTypes
  # A resource: its current value and its maximum ("PV 8 / 12"), in a box. At creation the player gives the maximum,
  # and the character starts full
  class Resource < Base
    KEY = "resource".freeze
    OWN_PARAMETERS = %w[max initial_from on_rest receives_damage absorbs_damage_for].freeze
    REFERENCES = { "initial_from" => "computed", "absorbs_damage_for" => "resource" }.freeze

    def partial
      "character_sheets/fields/stat"
    end

    def boxed?
      true
    end

    # In a plain form (the window of an NPC): its maximum in a field like a number, beside the lists (decision of 30
    # November: the box of a sheet left the window of an NPC with gaps), named as its maximum (« Points de vie max »,
    # decision of Anthony, 5 December: a game master lowered the maximum while lowering the hit points)
    FORM_PARTIAL = "character_sheets/fields/resource_maximum_field".freeze

    def form_partial_for(_field)
      FORM_PARTIAL
    end

    def form_flow_group(_field)
      :lists
    end

    def summary_group(_field)
      :boxes
    end

    def convert(typed_value, _field)
      maximum = Integer(typed_value.to_s.strip, 10, exception: false)
      maximum ? { "current" => maximum, "max" => maximum } : typed_value
    end

    def error_for(value, _field, **)
      return [:not_an_integer] unless value.is_a?(Hash) && value.values_at("current", "max").all?(Integer)
      return [:greater_than_or_equal_to, { count: 0 }] if value["max"].negative?

      [:invalid] unless value["current"].between?(0, value["max"])
    end

    # Read by its maximum
    def summary_text(value, _field)
      value.is_a?(Hash) ? ActiveSupport::NumberHelper.number_to_delimited(value["max"]) : nil
    end

    # A new maximum keeps what is left: the same value, no more than the maximum; full before, full after
    def keep_in_play(new_value, previous_value)
      return new_value unless new_value.is_a?(Hash) && previous_value.is_a?(Hash)
      return new_value if previous_value["current"] == previous_value["max"]

      new_value.merge("current" => [previous_value["current"].to_i, new_value["max"]].min)
    end

    def initial_value(value)
      { "current" => value, "max" => value }
    end

    def fixed_hint
      "game_tables.characters.new.resource_hint"
    end
  end
end
