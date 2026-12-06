# The tabs of the window of a player's character opened by the game master from the game room
# (game_tables/character_sheets/_window; decision of Anthony, 5 December: the same window as « Ma fiche » of the
# player, the game master adding what it manages), drawn as the tabs of a binder (WindowTabsHelper): « En jeu » first,
# then the parts its sheet has (GameRoomTools::SHEET_TABS). No « Fiche » (decision of Anthony, 6 December: « en
# trop »; the game master changes no score, its notes are at the end of « Détails »)
module GameTables
  module CharacterWindowTabsHelper
    IN_PLAY = "in_play".freeze
    # Written in full, so that a search for the file name finds them (rule of the project): the inventory as the game
    # master reads it, with what it does to an item (its curse, its persona); the rest as the player reads it
    TAB_PARTIALS = {
      IN_PLAY => "game_tables/character_sheets/in_play", "inventory" => "game_tables/character_sheets/inventory",
      "spell_cards" => "game_rooms/panels/spell_cards", "skills" => "game_rooms/panels/skills",
      "features" => "game_rooms/panels/features", "details" => "game_rooms/panels/details"
    }.freeze

    def character_window_panel_id(part)
      "character-window-panel-#{part}"
    end

    def character_window_tabs(game_room, character)
      [IN_PLAY, *game_room.sheet_tabs_of(character)]
    end

    def character_window_tab_name(part)
      return t("game_rooms.panels.character.in_play") if part == IN_PLAY

      t("game_rooms.panels.#{part}.title")
    end

    # The tab shown first: the one asked (« Inventaire » once an item was changed), else « En jeu »
    def character_window_selected_tab(asked_tab, parts)
      parts.index(asked_tab) || 0
    end
  end
end
