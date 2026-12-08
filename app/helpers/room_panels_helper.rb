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

  # The dice and the rules move by their title, like the small windows of the turn (Anthony, 8 December); « Référence »
  # is the rules of the game master
  MOVABLE_PANELS = %w[dice rules reference].freeze

  def game_room_panel_drag_data(panel)
    return {} unless MOVABLE_PANELS.include?(panel)

    { controller: "window-drag", action: "pointerdown->window-drag#start" }
  end

  # The hand on its title, as on the small windows of the turn
  HANDLE_CLASSES = "touch-none md:cursor-grab md:active:cursor-grabbing".freeze

  def game_room_panel_handle_attributes(panel)
    return {} unless MOVABLE_PANELS.include?(panel)

    { class: HANDLE_CLASSES, data: { window_drag_target: "handle" } }
  end
end
