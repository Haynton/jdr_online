# The heavy panels of the game room, loaded when opened in a frame (GameTables::RoomPanelsController): their catalogs
# and maps weighed 3 MB of the room of the game master
module RoomPanelsHelper
  LOADED_ON_OPENING = %w[items maps encounter reference].freeze

  def room_panel_loaded_on_opening?(panel)
    LOADED_ON_OPENING.include?(panel)
  end

  def game_room_panel_frame_id(panel)
    "#{game_room_panel_id(panel)}-content"
  end
end
