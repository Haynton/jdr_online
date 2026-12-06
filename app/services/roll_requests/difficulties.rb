module RollRequests
  # The difficulties offered under the number of the window « Demander un jet » (Anthony's request of 6 December: the
  # DC of who casts or strikes, never looked for): those of the players' characters, from their fields placed
  # roll_difficulty (the DC of their spells, of their features), then those the texts of the creatures of the board
  # write after the mark of the template (dice_rolls.checks.difficulty_mark: « DD 13 »). Each once
  class Difficulties
    Offer = Data.define(:name, :label, :value)

    def initialize(game_table)
      @game_table = game_table
      @mark = game_table.dice_rolls.dig("checks", "difficulty_mark").presence
    end

    def call
      (character_offers + creature_offers).uniq
    end

    # The difficulties the texts of a creature write after the mark of the template
    def written_by(character)
      return [] unless @mark

      texts = character.sheet.to_h.values.grep(String)
      texts.flat_map { |text| text.scan(difficulty_pattern).flatten }.map(&:to_i).uniq.sort
    end

    private

    def character_offers
      players.flat_map do |character|
        GameRoomPlaces.fields(character.sheet_fields, "roll_difficulty").filter_map do |field|
          value = Integer(value_of(character, field).to_s, exception: false)
          Offer.new(name: character.name, label: field["label"], value:) if value
        end
      end
    end

    def value_of(character, field)
      return character.sheet.to_h[field["key"]] if FieldTypes.of(field).stored?

      (@computed ||= {})[character.id] ||= character.computed_sheet_values[:values]
      @computed[character.id][field["key"]]
    end

    def creature_offers
      return [] unless @mark

      creatures.flat_map do |character|
        written_by(character).map { |value| Offer.new(name: character.name, label: @mark, value:) }
      end
    end

    def difficulty_pattern
      @difficulty_pattern ||= /(?<![[:alpha:]])#{Regexp.escape(@mark)}\s*(\d+)/
    end

    def players
      @game_table.participations.player.accepted.includes(:character).filter_map(&:character).select(&:complete?)
    end

    def creatures
      BoardCreatures.new(@game_table).all
    end
  end
end
