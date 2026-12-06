# What the game master changes on the sheet of a player's character, from the tab « Fiche » of its window in the game
# room (decisions of Anthony, 6 December: the values, never the choices): the scores of its abilities (the fields of
# type ability, converted by CharacterSheets::Builder, checked by CharacterSheetValidator; a score left blank stays as
# it was) and the notes of the game master. A new Constitution moves the maximum hit points, and the current ones as
# much (Character#follow_hit_point_maximum). Returns the scores changed, [label, before, after] each, for the feed;
# false when the sheet is refused, its errors on the character
module CharacterSheets
  class GameMasterValues
    def initialize(character, submitted_sheet:, gm_notes:)
      @character = character
      @submitted_sheet = submitted_sheet
      @gm_notes = gm_notes
    end

    def call
      scores_before = @character.sheet.slice(*ability_fields.pluck("key"))
      @character.sheet = @character.sheet.merge(submitted_scores)
      @character.gm_notes = @gm_notes.presence
      # Checked first: the hit points are worked out from valid scores only
      return false unless @character.valid?

      @character.follow_hit_point_maximum
      @character.save!
      changed_scores(scores_before)
    end

    private

    def ability_fields
      @ability_fields ||= @character.sheet_fields.select { |field| field["type"] == "ability" }
    end

    def submitted_scores
      Builder.new(fields: ability_fields, submitted_values: @submitted_sheet).call
    end

    def changed_scores(scores_before)
      ability_fields.filter_map do |field|
        before = scores_before[field["key"]]
        after = @character.sheet[field["key"]]
        [field["label"], before, after] unless before == after
      end
    end
  end
end
