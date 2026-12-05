# The map editor of the game room (game_rooms/_map_editor, decision of 29 November: the tools of the map editor in the
# game), for the game master: what the page needs, and where its panel of tools that build sits
module RoomMapToolsHelper
  # The editor, over the board: from 768 px, its pieces float where they belong (contents: the box itself takes no
  # room); below, the bar of tools, the panel and the bar of the editor are piled at the bottom of the screen, one
  # under the other (decision of 29 November: each at a height of its own, they ran over each other)
  EDITOR_CLASSES = %w[
    group/map-editor max-md:absolute max-md:inset-x-3 max-md:bottom-3 max-md:z-30 max-md:flex max-md:flex-col
    max-md:gap-2 md:contents
  ].join(" ").freeze
  # The bar of tools of the map editor, a row in the pile on a phone; from 768 px on the left, centred on the height
  TOOLBAR_CLASSES = [
    GameRoomHelper::ISLAND_CLASSES, "group/bar z-30 flex shrink-0 gap-0.5 overflow-x-auto p-1.5 no-scrollbar",
    "md:absolute md:top-1/2 md:left-3 md:max-h-[calc(100dvh-17rem)] md:-translate-y-1/2 md:flex-col",
    GameRoomToolbarHelper::TOOLBAR_WIDTH_CLASSES
  ].join(" ").freeze
  # The panel: on a phone, a drawer in the pile, above the bar of tools, shown only while opened from it
  # (PANEL_TOGGLE_CLASSES, data-panel-open on the editor; decision of Anthony, 5 December: always there, it hid
  # the map); from 768 px on the right, under the islands at the top, down to the bottom of the screen
  BUILD_PANEL_CLASSES = [
    GameRoomHelper::ISLAND_CLASSES, "z-30 flex min-h-0 flex-col overflow-hidden",
    "max-md:order-first max-md:hidden max-md:h-(--drawer-height,50dvh) max-md:group-data-panel-open/map-editor:flex",
    "md:absolute md:top-22 md:right-3 md:bottom-4 md:w-80"
  ].join(" ").freeze
  # The handle at the top of the drawer, on a phone (drawer_resize_controller.js): a pill in a band the whole width,
  # which the finger takes without scrolling the page (touch-none)
  PANEL_HANDLE_CLASSES = %w[
    flex h-6 w-full shrink-0 cursor-grab touch-none items-center justify-center focus-visible:outline-2
    focus-visible:-outline-offset-2 focus-visible:outline-focus-ring active:cursor-grabbing md:hidden
  ].join(" ").freeze
  # The button which opens and closes the panel on a phone, first in the bar of tools, gold tonal while open
  PANEL_TOGGLE_CLASSES = [
    MapEditorLayoutHelper::TOOLBAR_TOOL_CLASSES,
    "aria-expanded:bg-primary-soft aria-expanded:text-primary-soft-ink md:hidden"
  ].join(" ").freeze
  # The bar of the editor: on a phone at the top, across the width (decisions of Anthony, 5 December: at the bottom,
  # with the panel and the tools, it hid the map; the island of the settings and the way out gives way while the map
  # is edited, « Annuler » leads out); from 768 px at the bottom,
  # centred in the room left of the panel (decision of 29 November: centred on the whole width, it ran under the
  # panel): the panel and its margins take 21.5rem on the right
  BAR_CLASSES = [
    GameRoomHelper::ISLAND_CLASSES, "z-30 grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 gap-y-2 px-3 py-2.5",
    "max-md:fixed max-md:inset-x-3 max-md:top-3",
    "md:absolute md:bottom-4 md:left-[calc(50%-10.75rem)] md:max-w-[calc(100%-23rem)] md:-translate-x-1/2"
  ].join(" ").freeze

  # What the page needs (room_map_tools_controller.js, room_map_editor_controller.js): where to show or hide a trap,
  # where to save the map changed in the editor, where to draw a new one when the board is empty, the names of the
  # traps of the game
  def room_map_tools_data(game_table)
    event_labels = game_table.map_events.to_h { |event| [event["key"], event["label"]] }.to_json
    { room_map_tools_event_url_value: game_table_board_map_event_path(game_table),
      room_map_tools_event_move_url_value: game_table_board_map_event_move_path(game_table),
      room_map_tools_event_labels_value: event_labels,
      room_map_editor_layout_url_value: game_table_board_map_layout_path(game_table),
      room_map_editor_board_map_url_value: game_table_board_map_path(game_table),
      room_map_editor_event_labels_value: event_labels }
  end
end
