# What the game master changes on the map of the board during the game (decision of 29 November: the drawing of the
# map of the table changes for good, never the map of « Mes cartes » it was copied from; the editor of the map then
# shows the same). From the map editor of the game room: its floors, walls, doors, objects, blocked zones and traps,
# the way it is made (drawn or on a picture) and how its picture sits, the size of its grid and its picture itself
# (Anthony's requests); what the room cannot change is kept as the server has it (the tokens where the game begins),
# but those are taken away when the grid gets smaller (Anthony's decision of 30 November: the editor of the room does
# not move them with the drawing, one left outside the grid would refuse the map for good), and no blocked zone stays
# under a token of the layout (the layout would no longer be valid). And whether each event
# (a trap) is shown to the players, from the menu of its cell, and where it stands, dragged on the board. The tokens
# in play (board_tokens) are not touched here (BoardTokensEditor). Each change is saved, and checked again by
# MapLayoutValidator; false when nothing could be saved
module ChangedInPlay
  CHANGED_IN_PLAY = %w[floors edges objects blocked events mode picture].freeze

  # columns, rows: the size of the grid, when it changed; picture: a file sent for the map played on a picture
  def change_drawing_in_play(drawing, columns: nil, rows: nil, picture: nil)
    changed = drawing.slice(*CHANGED_IN_PLAY)
    self.layout = layout.except("tokens") if smaller_grid?(columns, rows)
    blocked = Array(changed["blocked"]) - starting_token_cells
    changed = blocked.empty? ? changed.except("blocked") : changed.merge("blocked" => blocked)
    self.layout = layout.except(*CHANGED_IN_PLAY).merge(changed)
    self.columns = columns if columns
    self.rows = rows if rows
    self.picture = picture if picture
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

  # A trap dragged on the board by the game master (Anthony's request): onto a cell of the grid without a trap
  def move_event(from, to)
    events = Array(layout["events"])
    event = events.find { |candidate| candidate.values_at("column", "row") == from }
    return false unless event && cell_in_grid?(to) && events.none? { |other| other.values_at("column", "row") == to }

    self.layout = layout.merge("events" => events.map do |placed|
      placed.equal?(event) ? placed.merge("column" => to.first, "row" => to.last) : placed
    end)
    save
  end

  private

  def smaller_grid?(new_columns, new_rows)
    (new_columns && new_columns < columns) || (new_rows && new_rows < rows)
  end

  def cell_in_grid?((column, row))
    column.is_a?(Integer) && row.is_a?(Integer) && column >= 0 && row >= 0 && column < columns && row < rows
  end

  def starting_token_cells
    Array(layout["tokens"]).map { |token| "#{token['column']},#{token['row']}" }
  end
end
