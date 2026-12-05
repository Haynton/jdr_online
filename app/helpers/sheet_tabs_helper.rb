# The tabs of « Ma fiche » of a player (game_rooms/panels/_character, decision of Anthony, 4 December), in its window
# (game_rooms/_sheet_window, decision of Anthony, 5 December): « En jeu » first, then the parts of
# GameRoomTools::SHEET_TABS the sheet has. Each part keeps the id of the panel it was
# (#game-room-panel-skills...); the sheet takes its own, the panel « Ma fiche » holding the id of its tool
module SheetTabsHelper
  SHEET_PART = "character".freeze
  SHEET_PART_PARTIAL = "game_rooms/panels/character_sheet".freeze
  SHEET_WINDOW_PARTIAL = "game_rooms/sheet_window".freeze
  # Drawn like the theme selector (shared/_theme_selector, decision of Anthony, 4 December: the pills of « Mes cartes »
  # did not read as tabs): one rail on the field background, the chosen tab a surface pill with a light shadow, in
  # bold; the others in ink (muted falls under 4.5 on the field background). The tabs of « Référence » of the game
  # master (game_rooms/panels/_reference); those of « Ma fiche » are the tabs of a window (WindowTabsHelper)
  SHEET_TAB_LIST_CLASSES = "flex gap-0.5 overflow-x-auto rounded-lg bg-field p-1 no-scrollbar".freeze
  SHEET_TAB_CLASSES = %w[
    h-8 flex-1 shrink-0 rounded-md px-2.5 text-xs font-medium whitespace-nowrap text-ink transition-colors
    hover:bg-surface/60 aria-selected:bg-surface aria-selected:font-semibold aria-selected:shadow-sm
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def sheet_tab_parts(game_room)
    [SHEET_PART, *game_room.sheet_tabs]
  end

  def sheet_tab_id(part)
    part == SHEET_PART ? "#{game_room_panel_id(SHEET_PART)}-sheet" : game_room_panel_id(part)
  end

  def sheet_tab_name(part)
    part == SHEET_PART ? t("game_rooms.panels.character.in_play") : t("game_rooms.panels.#{part}.title")
  end

  def sheet_tab_partial(part)
    part == SHEET_PART ? SHEET_PART_PARTIAL : GameRoomHelper::PANEL_PARTIALS.fetch(part)
  end
end
