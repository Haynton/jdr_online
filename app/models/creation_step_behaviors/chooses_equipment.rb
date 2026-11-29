module CreationStepBehaviors
  # The step offers the starting equipment of the class and the background (CharacterSheets::StartingEquipment). The
  # choices are fields of the sheet (equipment_option), saved with the others: on its own step, what was sent is
  # checked (CharacterSheetValidator), never dropped without a word
  class ChoosesEquipment < Base
    KEY = "chooses_equipment".freeze

    def form_partial
      "game_tables/character_steps/equipment_choices"
    end

    def summary_partial
      "character_sheets/summary/equipment"
    end

    def grows_while_choosing?
      true
    end

    # The magic items of a character created above level 1 (CharacterHigherLevelEquipment), checked on its step
    # Shown unless the table gives no equipment (StartingEquipmentMethods::Nothing) and the level no magic item
    def shown?(game_table, _picked_effects, sheet = {})
      return true if game_table.starting_equipment_method.gives_equipment?

      game_table.higher_level_equipment_tier(level_of(game_table, sheet)).present?
    end

    def fill(character, starting_magic_items: nil, **)
      character.checks_starting_magic_items = true
      character.choose_starting_magic_items(starting_magic_items)
    end

    # A class changed on another step drops an equipment choice it does not offer, and a magic item it no longer gives
    def keep_offered(character)
      character.sheet = CharacterSheets::StartingEquipment.new(character).keep_offered(character.sheet)
      character.keep_offered_magic_items
    end
  end
end
