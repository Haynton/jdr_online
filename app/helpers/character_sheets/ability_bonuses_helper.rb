# The bonus of the background on the abilities step (decision, rules of 2024): each ability its option raises gets +0
# up to the max_per_ability of the field (+2), the help of the field says the rule in the words of the game. Its
# tokens are placed on the cards (ability_tokens_controller.js), which keep to the total and to the maximum on one
# ability; the note under a card says what it holds (ability_bonus_note_template). The bonus is kept apart from the
# score typed (CharacterSheets::Calculator adds them)
module CharacterSheets
  module CharacterSheets::AbilityBonusesHelper
    BONUS_PLACEHOLDER = "%{bonus}".freeze # rubocop:disable Style/FormatStringToken

    def ability_bonus_field(fields)
      fields.find { |field| field["type"] == "ability_bonuses" }
    end

    # +0 up to the max_per_ability of the field
    def ability_bonus_choices(bonus_field)
      FieldTypes.of(bonus_field).choices(bonus_field)
    end

    # The abilities the option picked raises (ability_bonus_choices of the background chosen at the first step)
    def raised_ability_keys(character, bonus_field)
      return [] unless bonus_field

      picked_list_effects(character, bonus_field)["ability_bonus_choices"].to_a
    end

    # The option picked in the list that gives the bonus (the background), nil before a choice
    def bonus_source_option(character, bonus_field)
      character.sheet[bonus_field["from"]].presence
    end

    def placed_ability_bonus(character, bonus_field, ability_key)
      character.sheet[bonus_field["key"]].to_h[ability_key].to_i
    end

    # "incl. +%{bonus} Soldier", written under the score of a tile by character_sheet_controller.js, which keeps
    # the placeholder for the bonus placed
    def ability_bonus_note_template(character, bonus_field)
      t("game_tables.characters.new.bonus_included", bonus: BONUS_PLACEHOLDER,
                                                     option: bonus_source_option(character, bonus_field))
    end

    def ability_bonus_input_name(bonus_field, ability_key)
      "character[sheet][#{bonus_field['key']}][#{ability_key}]"
    end

    # "Constitution, Intelligence et Sagesse": the abilities raised, by their labels
    def raised_ability_labels(character, bonus_field)
      labels = character.sheet_fields.to_h { |field| [field["key"], field["label"]] }
      raised_ability_keys(character, bonus_field).filter_map { |ability_key| labels[ability_key] }.to_sentence
    end

    # The controllers of the abilities section: the way to get the scores (a roll, an array, a point buy), without the
    # empty values but keeping false (no rolls again): compact_blank would take it away
    def abilities_section_data(character)
      ability_method_data(character).reject { |_key, value| value.nil? || value == "" }
    end

    private

    def picked_list_effects(character, bonus_field)
      list = character.sheet_fields.find { |field| field["key"] == bonus_field["from"] }
      list&.dig("effects", character.sheet[bonus_field["from"]].to_s).to_h
    end
  end
end
