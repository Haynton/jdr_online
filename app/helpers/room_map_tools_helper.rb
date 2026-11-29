# The map editor of the game room (game_rooms/_map_editor, decision of 29 November: the tools of the map editor in the
# game), for the game master: what the page needs, and where its panel of tools that build sits
module RoomMapToolsHelper
  # The tools that build, on the right, under the islands at the top, down to the bottom of the screen (beside the bar
  # at the bottom of the editor); on a phone, the lower part of the screen over that bar
  BUILD_PANEL_CLASSES = [
    GameRoomHelper::ISLAND_CLASSES,
    "absolute right-3 bottom-24 left-3 z-30 flex max-h-[40dvh] flex-col overflow-hidden",
    "md:top-22 md:bottom-4 md:left-auto md:max-h-none md:w-80"
  ].join(" ").freeze

  # Where to save the drawing, where to show or hide a trap, the names of the traps of the game
  def room_map_tools_data(game_table)
    { room_map_tools_layout_url_value: game_table_board_map_layout_path(game_table),
      room_map_tools_event_url_value: game_table_board_map_event_path(game_table),
      room_map_tools_event_labels_value: game_table.map_events.to_h { |event| [event["key"], event["label"]] }.to_json }
  end
end
