# The conditions of a fighter in the game room (FighterConditions), always kept by its character: a player's are sent
# by GameTables::CharacterConditionsController; an NPC's or an enemy's by its token on its card
# (GameTables::BoardTokens::ConditionsController, TokenHitPoints#conditions_holder) or by itself in the tab « En jeu »
# of its window, placed on the board or not (GameTables::NpcConditionsController)
module FighterConditionsHelper
  CHIP_CLASSES = "inline-flex h-7 items-center rounded-full bg-primary-soft text-xs font-medium " \
                 "text-primary-soft-ink ring-1 ring-primary-soft-ink/50 ring-inset".freeze
  # The same conditions on the player's own turn card (decision D5 of 8 December): a flat tag on one reserved line,
  # its details cut first; what the player keeps up (held) in the gold tone, with its cross to end it
  CARD_CHIP_CLASSES = "inline-flex h-5.5 items-center gap-1 overflow-hidden rounded-md px-1.75 " \
                      "text-xs font-semibold whitespace-nowrap".freeze
  CARD_CHIP_TONE_CLASSES = { told: "bg-field text-ink", held: "bg-primary-soft pr-0.75 text-primary-soft-ink" }.freeze
  # On a narrow line only the details are cut by « … »; the name stays whole, up to 160 px (a long homebrew name)
  CARD_CHIP_LABEL_CLASSES = "max-w-40 shrink-0 truncate".freeze
  CARD_CHIP_DETAILS_CLASSES = { told: "min-w-0 truncate text-xs font-medium text-ink/72",
                                held: "min-w-0 truncate text-xs font-medium" }.freeze
  CARD_CHIP_END_CLASSES = "grid size-4 shrink-0 cursor-pointer place-items-center rounded-full " \
                          "hover:bg-current/14".freeze
  # The stance to take (the rage), a chip that is a button (game_rooms/vitals/_stance_chip)
  CARD_CHIP_STANCE_CLASSES = %w[
    inline-flex h-5.5 shrink-0 cursor-pointer items-center gap-1 rounded-md bg-field px-1.75 text-xs font-semibold
    whitespace-nowrap text-ink enabled:hover:bg-surface-raised disabled:cursor-not-allowed disabled:opacity-50
  ].join(" ").freeze
  # « +2 »: the states left out, all listed in « Ma fiche »
  CARD_CHIP_MORE_CLASSES = "inline-flex h-5.5 shrink-0 cursor-pointer items-center rounded-md bg-field px-1.75 " \
                           "text-xs font-semibold text-ink hover:bg-surface-raised".freeze

  # The − and + of a condition with levels, round inside its chip
  LEVEL_BUTTON_CLASSES = "flex size-6 cursor-pointer items-center justify-center rounded-full text-sm font-bold " \
                         "hover:bg-surface disabled:cursor-default disabled:opacity-40 " \
                         "disabled:hover:bg-transparent".freeze

  # A fighter offered as the source of a condition in the window of the conditions (game_rooms/_conditions_dialog)
  SOURCES_ID = "game-room-condition-sources".freeze
  SOURCE_CLASSES = "flex h-11 w-full cursor-pointer items-center gap-2.5 rounded-lg border border-line px-3 " \
                   "text-left text-sm font-semibold text-ink transition-colors hover:border-chosen-line " \
                   "hover:bg-surface-raised " \
                   "focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring".freeze

  # Only a chip with details gives way on a narrow line: its details are cut, every name stays whole
  def card_chip_classes(tone, with_details: false)
    [CARD_CHIP_CLASSES, CARD_CHIP_TONE_CLASSES.fetch(tone), with_details ? "min-w-0 shrink" : "shrink-0"]
  end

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
