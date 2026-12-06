module CharacterSheets
  # The name the field of the items gives a type of damage (« perforant » for "piercing"), the type as written for an
  # item whose field is a text (a table made before the types). Read by WeaponAttacks and UnarmedStrikes
  class DamageTypeNames
    def initialize(game_table)
      @field = game_table.current_template_fields("item_fields").find { |field| field["key"] == "damage_type" }
    end

    def name_of(damage_type)
      return unless damage_type

      @field ? FieldTypes.of(@field).summary_text(damage_type, @field) : damage_type
    end
  end
end
