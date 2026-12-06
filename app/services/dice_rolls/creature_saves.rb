module DiceRolls
  # The saving throws of a creature: an ability of its sheet each, with the bonus its texts give after the abbreviation
  # of the ability (the bestiary writes « jets de sauvegarde : Dex +3, Con +6 »), its modifier otherwise
  class CreatureSaves
    Save = Data.define(:key, :abbreviation, :label, :bonus)

    def initialize(character)
      @character = character
      @sheet = character.sheet.to_h
    end

    def all
      @character.sheet_fields.filter_map do |field|
        next unless field["type"] == "ability" && @sheet[field["key"]].is_a?(Integer)

        Save.new(key: field["key"], abbreviation: field["abbreviation"].presence || field["label"],
                 label: field["label"], bonus: written_bonus_after(field["abbreviation"]) || modifier(field))
      end
    end

    def find(key)
      all.find { |save| save.key == key }
    end

    # The bonus the texts of the creature write after these words (« Dex +3 », « Discrétion +6 »), nil without one
    def written_bonus_after(words)
      return if words.blank?

      pattern = /(?<![[:alpha:]])#{Regexp.escape(words)}\s*([+\-−])\s*(\d+)/i
      sign, number = @sheet.values.grep(String).lazy.filter_map { |text| text.match(pattern)&.captures }.first
      return unless number

      sign == "+" ? number.to_i : -number.to_i
    end

    private

    def modifier(field)
      ModifierRules.modifier(@sheet[field["key"]], field["modifier"])
    end
  end
end
