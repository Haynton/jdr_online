# What the game master changes on the map of the board during the game (decision of 29 November: the drawing of the
# map of the table changes for good, never the map of « Mes cartes » it was copied from; the editor of the map then
# shows the same). Its drawing, from the map editor of the game room: its floors, walls, doors, objects, blocked zones
# and traps; what the room cannot change is kept as the server has it (the tokens where the game begins, the way the
# map is made and its picture), and no blocked zone stays under a token of the layout (the layout would no
# longer be valid). And whether each event (a trap) is shown to the players, from the menu of its cell. The tokens in
# play (board_tokens) are not touched. Each change is saved, and checked again by MapLayoutValidator; false when
# nothing could be saved
module ChangedInPlay
  CHANGED_IN_PLAY = %w[floors edges objects blocked events].freeze

  def change_drawing_in_play(drawing)
    changed = drawing.slice(*CHANGED_IN_PLAY)
    blocked = Array(changed["blocked"]) - starting_token_cells
    changed = blocked.empty? ? changed.except("blocked") : changed.merge("blocked" => blocked)
    self.layout = layout.except(*CHANGED_IN_PLAY).merge(changed)
    save
  end

  def show_event(column, row, hidden:)
    events = Array(layout["events"])
    event = events.find { |candidate| candidate.values_at("column", "row") == [column, row] }
    return false unless event

    self.layout = layout.merge("events" => events.map do |placed|
      placed.equal?(event) ? placed.merge("hidden" => hidden) : placed
    end)
    save
  end

  private

  def starting_token_cells
    Array(layout["tokens"]).map { |token| "#{token['column']},#{token['row']}" }
  end
end
