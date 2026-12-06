module RollRequests
  # What a creature adds to a field of the sheet of the players asked by the game master (its sheet is another one,
  # written by the bestiary): an ability, its modifier; a field based on an ability, the bonus its texts write after
  # the label of the field (« Discrétion +6 »); a saving throw (a field whose label names its ability, like
  # RollRequestChoices#shown_label), its save (DiceRolls::CreatureSaves); the modifier of the ability otherwise
  class CreatureModifier
    def initialize(creature, field)
      @creature = creature
      @field = field
      @saves = DiceRolls::CreatureSaves.new(creature)
    end

    def value
      return ability_modifier(@field["key"]) if @field["type"] == "ability"

      written_bonus || save_bonus || ability_modifier(@field["based_on"])
    end

    private

    def ability_modifier(key)
      ability = @creature.sheet_fields.find { |field| field["key"] == key && field["type"] == "ability" }
      score = @creature.sheet.to_h[key]
      ability && score.is_a?(Integer) ? ModifierRules.modifier(score, ability["modifier"]) : 0
    end

    def written_bonus
      @saves.written_bonus_after(@field["label"])
    end

    def save_bonus
      save = @saves.find(@field["based_on"])
      save.bonus if save && @field["label"].downcase.include?(save.label.downcase)
    end
  end
end
