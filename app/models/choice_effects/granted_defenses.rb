module ChoiceEffects
  # The damage types an option makes its character immune, resistant or vulnerable to, by kind of DamageDefenses::KINDS
  # (the dwarf: { "resistance" => ["poison"] }), read by the server when it takes a damage (CharacterDamageDefenses),
  # never written on the sheet: the option changed, they go with it. Under the label of the field of the sheet that
  # lists that kind, by the names of the types (« Résistances : poison »)
  class GrantedDefenses < Base
    KEY = "damage_defenses".freeze

    # By kind of DamageDefenses::KINDS, a list of keys of types (also the defenses of a stance, StancesCheck)
    def self.valid_value?(value)
      value.is_a?(Hash) && value.all? do |kind, types|
        DamageDefenses::KINDS.include?(kind) && types.is_a?(Array) && types.all?(String)
      end
    end

    def value_errors(value, **)
      self.class.valid_value?(value) ? [] : [[:unknown_effect_value, { effect: KEY, value: value.to_s }]]
    end

    def facts(value, fields_by_key)
      return [] unless self.class.valid_value?(value)

      value.filter_map do |kind, types|
        field = fields_by_key.values.find { |candidate| candidate["damage_defense"] == kind }
        [field["label"], FieldTypes.of(field).summary_text(types, field)] if field
      end
    end
  end
end
