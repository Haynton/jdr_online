module CreationStepBehaviors
  # The step offers the groups of choices of the class at the level of the character (CharacterSheets::ClassChoices:
  # invocations, metamagic...), and keeps those picked: on a step of their own (decision of 28 November: under the
  # skills, the invocations of a warlock made a page of 1 700 px), shown when an option picked (the class, the
  # subclass) gives something to pick at its level
  class ChoosesClassChoices < Base
    KEY = "chooses_class_choices".freeze

    def shown?(game_table, picked_effects, sheet = {})
      level = level_of(game_table, sheet)
      picked_effects.any? do |effects|
        effects[ChoiceEffects::ClassChoices::KEY].to_h.values.any? { |by_level| by_level.to_a[level - 1].to_i.positive? }
      end
    end

    def form_partial
      "game_tables/character_steps/class_choices"
    end

    # Nothing in the block of its step: the options picked are with the features of the sheet, each with its summary
    # (CharacterSheets::Features, character_sheets/summary/_features)
    def summary_partial; end

    def fill(character, class_choices: nil, **)
      character.choose_class_choices(class_choices)
    end

    # A class changed on another step drops the groups it no longer gives
    def keep_offered(character)
      character.keep_offered_class_choices
    end
  end
end
