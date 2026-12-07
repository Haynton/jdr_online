# What stops a token on a map of a table, read from its layout (cells counted from 0). Low walls, doors, water and
# objects are crossed: the game master decides during the game (decisions of Anthony).
#
#   blocked_cells: [[column, row], ...]   # the empty ground of a drawn map, the cells painted in « Zones bloquantes »
#   blocked_sides: ["3,4|4,4", ...]       # the walls of rooms and stones, the walls by hand, the sides painted
class MapPassage
  DOOR = "door".freeze
  # The four neighbours of a cell
  NEIGHBOUR_OFFSETS = [[1, 0], [-1, 0], [0, 1], [0, -1]].freeze

  include Steps

  def initialize(map, creature_cells: [])
    @layout = map.layout.to_h
    @columns = map.columns.to_i
    @rows = map.rows.to_i
    @creature_cells = creature_cells.to_a
  end

  def blocked_cells
    painted = Array(@layout["blocked"]).map { |cell_key| cell_position(cell_key) } + @creature_cells
    return painted.uniq.sort if on_picture?

    (empty_cells + painted).uniq.sort
  end

  def blocked_sides
    painted = Array(@layout["blocked_sides"])
    return painted.uniq.sort if on_picture?

    walled_by_floors = floors.flat_map { |cell_key, floor| blocked_sides_of(cell_position(cell_key), floor) }
    (walled_by_floors + walls_put_by_hand + painted).uniq.sort
  end

  private

  def on_picture?
    @layout["mode"] == "picture"
  end

  # The floors known to the registry, by cell
  def floors
    @floors ||= @layout["floors"].to_h.filter_map do |cell_key, floor_key|
      floor = MapFloors.find(floor_key)
      [cell_key, floor] if floor
    end.to_h
  end

  def walls_put_by_hand
    @layout["edges"].to_h.filter_map { |side_key, edge_key| side_key if MapEdges.find(edge_key)&.blocks_tokens? }
  end

  def empty_cells
    (0...@columns).to_a.product((0...@rows).to_a).reject { |column, row| floors.key?("#{column},#{row}") }
  end

  # Only towards another floor: a token never stands on the empty ground, so the side does not matter there
  def blocked_sides_of((column, row), floor)
    NEIGHBOUR_OFFSETS.filter_map do |column_offset, row_offset|
      neighbour_key = "#{column + column_offset},#{row + row_offset}"
      neighbour = floors[neighbour_key]
      next unless neighbour

      side_key = ["#{column},#{row}", neighbour_key].sort.join("|")
      side_key if @layout["edges"].to_h[side_key] != DOOR && walled?(floor, neighbour)
    end
  end

  # Like map_editor/map_renderer.js (collectSides): only the walls drawn, so two floors side by side are never walled
  def walled?(floor, neighbour)
    return floor.walls_block? if neighbour.open? && !floor.air?
    return neighbour.walls_block? if floor.open? && !neighbour.air?

    false
  end

  def cell_position(cell_key)
    cell_key.to_s.split(",").map(&:to_i)
  end
end
