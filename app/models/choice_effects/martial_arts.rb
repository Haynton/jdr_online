module ChoiceEffects
  # The Martial Arts of a class (Anthony's bug 11 of 6 December, SRD 5.2.1: the monk), without armour nor shield: its
  # weapons (weapons: the trainings or the kinds of weapons, simple-weapons, shortswords; in melee only) attack with the
  # better of the melee ability and its own (ability: Dexterity), and roll its die when it is bigger than theirs (dice:
  # the sides of the die at each level of the class, 20 numbers), its unarmed strike too; bonus_strike_action, the
  # action of a turn a second unarmed strike spends (« Action bonus »). Read by CharacterSheets::MartialArts
  class MartialArts < Base
    KEY = "martial_arts".freeze
    TARGET_TYPE = "ability".freeze
    PARAMETERS = %w[weapons ability dice bonus_strike_action].freeze

    def target_keys(value)
      value.is_a?(Hash) ? [value["ability"].to_s] : []
    end

    def value_errors(value, **)
      return [] if valid?(value)

      [[:unknown_effect_value, { effect: KEY, value: value.to_s.truncate(60) }]]
    end

    def facts(value, fields_by_key)
      return [] unless valid?(value)

      ability = labels_of([value["ability"]], fields_by_key).first
      text = I18n.t("game_tables.choice_summaries.martial_arts_value", sides: value["dice"].first, ability:)
      [[fact_label(:martial_arts), text]]
    end

    private

    def valid?(value)
      value.is_a?(Hash) && (value.keys - PARAMETERS).empty? && value["ability"].is_a?(String) &&
        valid_weapons?(value["weapons"]) && valid_dice?(value["dice"]) &&
        [NilClass, String].include?(value["bonus_strike_action"].class)
    end

    def valid_weapons?(weapons)
      weapons.is_a?(Array) && weapons.any? && weapons.all?(String)
    end

    # One die per level of the class
    def valid_dice?(dice)
      Spellcasting.level_table?(dice) && dice.all? { |sides| DiceRolls::Roller::SIDES.include?(sides) }
    end
  end
end
