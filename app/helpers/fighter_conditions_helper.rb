# The conditions of a fighter in the game room (FighterConditions), always kept by its character: a player's are sent
# by GameTables::CharacterConditionsController; an NPC's or an enemy's by its token on its card
# (GameTables::BoardTokens::ConditionsController, TokenHitPoints#conditions_holder) or by itself in the tab « En jeu »
# of its window, placed on the board or not (GameTables::NpcConditionsController)
module FighterConditionsHelper
  CHIP_CLASSES = "inline-flex h-7 items-center rounded-full bg-primary-soft text-xs font-medium " \
                 "text-primary-soft-ink ring-1 ring-primary-soft-ink/50 ring-inset".freeze
  # The − and + of a condition with levels, round inside its chip
  LEVEL_BUTTON_CLASSES = "flex size-6 cursor-pointer items-center justify-center rounded-full text-sm font-bold " \
                         "hover:bg-surface disabled:cursor-default disabled:opacity-40 " \
                         "disabled:hover:bg-transparent".freeze

  # A fighter offered as the source of a condition in the window of the conditions (game_rooms/_conditions_dialog)
  SOURCE_CLASSES = "flex h-11 w-full cursor-pointer items-center gap-2.5 rounded-lg border border-line px-3 " \
                   "text-left text-sm font-semibold text-ink transition-colors hover:border-chosen-line " \
                   "hover:bg-surface-raised " \
                   "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring".freeze

  # « Effrayé · Loup » with its source, « Épuisement 2 » with its level
  def fighter_condition_chip_label(condition)
    level, source = condition.values_at("level", "source_name")
    return "#{condition['label']} #{level}" if level
    return condition["label"] unless source

    t("game_rooms.combat_strip.condition_with_source", label: condition["label"], source:)
  end

  # The list of the conditions of a fighter, its chips removing each (game_rooms/_fighter_conditions)
  def fighter_conditions_list(fighter_owner)
    render "game_rooms/fighter_conditions", owner_key: fighter_conditions_owner_key(fighter_owner),
                                            entries: fighter_conditions_holder(fighter_owner).condition_entries,
                                            path_of: ->(key) { fighter_condition_path(fighter_owner, key) }
  end

  # Where « Ajouter un état » sends the condition picked
  def fighter_conditions_path(fighter_owner)
    if token?(fighter_owner)
      return game_table_board_token_conditions_path(fighter_owner.character.game_table, fighter_owner)
    end
    return game_table_npc_conditions_path(fighter_owner.game_table, fighter_owner) unless fighter_owner.pc?

    game_table_character_vital_conditions_path(fighter_owner.game_table, fighter_owner)
  end

  private

  def fighter_condition_path(fighter_owner, key)
    if token?(fighter_owner)
      return game_table_board_token_condition_path(fighter_owner.character.game_table, fighter_owner, key)
    end
    return game_table_npc_condition_path(fighter_owner.game_table, fighter_owner, key) unless fighter_owner.pc?

    game_table_character_vital_condition_path(fighter_owner.game_table, fighter_owner, key)
  end

  # « token-34 » on its card, « npc-12 » in the window of a creature, « character-12 » for a player
  def fighter_conditions_owner_key(fighter_owner)
    return "token-#{fighter_owner.id}" if token?(fighter_owner)

    fighter_owner.pc? ? "character-#{fighter_owner.id}" : "npc-#{fighter_owner.id}"
  end

  def fighter_conditions_holder(fighter_owner)
    token?(fighter_owner) ? fighter_owner.conditions_holder : fighter_owner
  end

  def token?(fighter_owner)
    fighter_owner.is_a?(BoardToken)
  end
end
