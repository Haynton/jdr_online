# The tabs of the window of a player's character opened by the game master from the game room
# (game_tables/character_sheets/_window; decision of Anthony, 5 December: the same window as « Ma fiche » of the
# player, the game master adding what it manages), drawn as the tabs of a binder (WindowTabsHelper): « En jeu » first,
# then the parts its sheet has (GameRoomTools::SHEET_TABS), then « Fiche », the values the game master changes (its
# abilities and their notes, GameTables::CharacterValuesController; decisions of Anthony, 6 December), last as in the
# window of a creature
module GameTables
  module CharacterWindowTabsHelper
    IN_PLAY = "in_play".freeze
    SHEET = "sheet".freeze
    # Written in full, so that a search for the file name finds them (rule of the project): the inventory as the game
    # master reads it, with what it does to an item (its curse, its persona); the rest as the player reads it
    TAB_PARTIALS = {
      IN_PLAY => "game_tables/character_sheets/in_play", "inventory" => "game_tables/character_sheets/inventory",
      "skills" => "game_rooms/panels/skills", "features" => "game_rooms/panels/features",
      "details" => "game_rooms/panels/details", SHEET => "game_tables/character_sheets/values"
    }.freeze

    def character_window_tabs(game_room, character)
      [IN_PLAY, *game_room.sheet_tabs_of(character), SHEET]
    end

    def character_window_tab_name(part)
      return t("game_rooms.panels.character.in_play") if part == IN_PLAY
      return t("game_tables.character_sheets.values.tab") if part == SHEET

      t("game_rooms.panels.#{part}.title")
    end

    # The tab shown first: the one asked (« Inventaire » once an item was changed), else « En jeu »
    def character_window_selected_tab(asked_tab, parts)
      parts.index(asked_tab) || 0
    end
  end
end
