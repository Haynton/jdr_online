# The sheet a form saves over a sheet already in play (the window of an NPC): each value as the form gives it, except
# what the type of its field keeps from play (FieldTypes::Base#keep_in_play: the hit points a creature has left, never
# raised back to its maximum by a change of its name), and the values of the fields the form never shows (internal:
# its temporary hit points, set in « En jeu »), kept as they were
module CharacterSheets
  class InPlayValues
    def initialize(fields:, previous_sheet:, submitted_sheet:)
      @fields = fields
      @previous_sheet = previous_sheet.to_h
      @submitted_sheet = submitted_sheet
    end

    def call
      @fields.each_with_object(@submitted_sheet.dup) do |field, sheet|
        key = field["key"]
        next unless @previous_sheet.key?(key)
        next sheet[key] = @previous_sheet[key] if field["internal"]
        next unless sheet.key?(key)

        sheet[key] = FieldTypes.of(field).keep_in_play(sheet[key], @previous_sheet[key])
      end
    end
  end
end
