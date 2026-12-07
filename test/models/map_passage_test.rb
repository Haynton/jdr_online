require "test_helper"

# What stops a token on a map of a table (MapPassage): the empty ground and the cells painted, the walls a room or
# stones draw by themselves, the walls put by hand; never a low wall, a door, nor water
class MapPassageTest < ActiveSupport::TestCase
  test "the empty ground and the painted cells are blocked, the floors and the water are not" do
    passage = passage_of(floors: { "0,0" => "room", "1,0" => "water", "0,1" => "outdoors" }, blocked: ["1,0"])

    assert_equal [[1, 0], [1, 1]], passage.blocked_cells
  end

  test "the wall of a room or of stones towards open air stops a token; a door in it, the low wall, the bank do not" do
    floors = { "0,0" => "room", "1,0" => "open_air", "0,2" => "stone", "1,2" => "open_air",
               "0,4" => "enclosure", "1,4" => "open_air", "0,6" => "room", "1,6" => "open_air",
               "0,8" => "water", "1,8" => "open_air" }
    passage = passage_of(floors:, edges: { "0,6|1,6" => "door" })

    assert_equal ["0,0|1,0", "0,2|1,2"], passage.blocked_sides
  end

  test "two floors side by side never stop a token, stones beside a room neither" do
    floors = { "0,0" => "stone", "1,0" => "room", "0,1" => "room", "1,1" => "room", "2,1" => "outdoors" }
    passage = passage_of(floors:)

    assert_empty passage.blocked_sides
  end

  test "the walls put by hand inside a map stop a token; the low walls and the doors do not" do
    floors = { "0,0" => "room", "1,0" => "room", "2,0" => "room", "3,0" => "room", "4,0" => "room", "5,0" => "room" }
    edges = { "0,0|1,0" => "wall", "1,0|2,0" => "stone_wall", "2,0|3,0" => "low_wall", "3,0|4,0" => "door" }
    passage = passage_of(floors:, edges:, size: [6, 1])

    assert_equal ["0,0|1,0", "1,0|2,0"], passage.blocked_sides
    assert_nil passage.step_cost([0, 0], [1, 0])
    assert_equal 1, passage.step_cost([2, 0], [3, 0])
    assert_nil passage.path_cost([5, 0], [0, 0])
  end

  test "a wall put by hand across a room leaves its door as the only way through" do
    floors = room_floors(3, 3)
    edges = { "0,1|1,1" => "wall", "1,1|2,1" => "door", "1,0|1,1" => "wall", "1,1|1,2" => "wall" }
    passage = passage_of(floors:, edges:, size: [3, 3])

    assert_equal [[2, 1], [1, 1]], passage.path([2, 1], [1, 1])
    assert_equal [[1, 0], [2, 0], [1, 1]], passage.path([1, 0], [1, 1])
    assert_equal 3, passage.path_cost([1, 0], [1, 1])
    assert_nil passage.step_cost([0, 1], [1, 1])
  end

  test "on a map played on a picture, only the painted cells are blocked" do
    passage = passage_of(floors: {}, blocked: ["2,3"], mode: "picture")

    assert_equal [[2, 3]], passage.blocked_cells
    assert_empty passage.blocked_sides
  end

  test "a side painted blocked stops a token, on a drawn map as on a picture" do
    drawn = passage_of(floors: room_floors(2, 1), blocked_sides: ["0,0|1,0"], size: [2, 1])
    on_picture = passage_of(floors: {}, blocked_sides: ["0,0|1,0"], mode: "picture", size: [2, 1])

    [drawn, on_picture].each do |passage|
      assert_equal ["0,0|1,0"], passage.blocked_sides
      assert_nil passage.step_cost([0, 0], [1, 0])
    end
  end

  test "a step to the side costs 1, never into a blocked cell nor across a wall" do
    passage = passage_of(floors: room_floors(3, 3, walled: { "1,1" => "open_air" }), blocked: ["2,0"], size: [3, 3])

    assert_equal 1, passage.step_cost([0, 0], [1, 0])
    assert_nil passage.step_cost([1, 0], [2, 0])
    assert_nil passage.step_cost([1, 0], [1, 1])
  end

  test "a diagonal step costs 1 with both ways around free, 2 around the corner of a wall, never between two walls" do
    open_floor = passage_of(floors: room_floors(2, 2))
    assert_equal 1, open_floor.step_cost([0, 0], [1, 1])

    one_wall = passage_of(floors: room_floors(2, 2, walled: { "1,0" => "open_air" }))
    assert_equal 2, one_wall.step_cost([0, 0], [1, 1])

    two_walls = passage_of(floors: room_floors(2, 2, walled: { "1,0" => "open_air", "0,1" => "open_air" }))
    assert_nil two_walls.step_cost([0, 0], [1, 1])
  end

  test "every second diagonal step costs 2: a free diagonal costs 1 then 2, a step to the side keeps the alternation" do
    passage = passage_of(floors: room_floors(2, 2))

    assert_equal [1, true], step_of(passage, [0, 0], [1, 1])
    assert_equal [2, false], step_of(passage, [0, 0], [1, 1], next_diagonal_doubled: true)
    assert_equal [1, true], step_of(passage, [0, 0], [1, 0], next_diagonal_doubled: true)
    assert_equal 2, passage.step_cost([0, 0], [1, 1], next_diagonal_doubled: true)
  end

  test "a diagonal around the corner of a wall costs 2, never 3, and the next diagonal costs 1" do
    one_wall = passage_of(floors: room_floors(2, 2, walled: { "1,0" => "open_air" }))

    assert_equal [2, false], step_of(one_wall, [0, 0], [1, 1])
    assert_equal [2, false], step_of(one_wall, [0, 0], [1, 1], next_diagonal_doubled: true)
  end

  test "the cheapest way counts every second diagonal as 2, from the alternation it starts with" do
    passage = passage_of(floors: room_floors(4, 4), size: [4, 4])

    assert_equal 4, passage.path_cost([0, 0], [3, 3])
    assert_equal 3, passage.path_cost([0, 0], [2, 2])
    assert_equal 2, passage.path_cost([0, 0], [2, 1])
    assert_equal 2, passage.path_cost([0, 0], [1, 1], next_diagonal_doubled: true)
    assert_equal 5, passage.path_cost([0, 0], [3, 3], next_diagonal_doubled: true)
  end

  test "each cell of the cheapest way says what it cost to get there and whether the next diagonal costs 2" do
    passage = passage_of(floors: room_floors(4, 4), size: [4, 4])

    way = passage.way([0, 0], [3, 3], next_diagonal_doubled: true)
    assert_equal [[[0, 0], 0, true], [[1, 1], 2, false], [[2, 2], 3, true], [[3, 3], 5, false]],
                 way.map { |point| [point.cell, point.cost, point.next_diagonal_doubled] }
    assert_nil passage_of(floors: room_floors(2, 2, walled: { "1,1" => "open_air" })).way([0, 0], [1, 1])
  end

  test "the cheapest way goes straight rather than around when both cost the same" do
    passage = passage_of(floors: room_floors(4, 4), size: [4, 4])

    assert_equal [[0, 0], [1, 0], [2, 0], [3, 0]], passage.path([0, 0], [3, 0])
  end

  test "the cells of the cheapest way, from the start to the arrival" do
    floors = room_floors(5, 3, walled: { "2,0" => "open_air", "2,1" => "open_air" })
    passage = passage_of(floors:, size: [5, 3])

    way = passage.path([0, 0], [4, 0])
    assert_equal [[0, 0], [4, 0]], [way.first, way.last]
    assert_includes way, [2, 2]
    assert_equal [[1, 1]], passage.path([1, 1], [1, 1])
    assert_nil passage.path([0, 0], [2, 0])
  end

  test "the cheapest way goes around a wall; none leads into a walled room" do
    floors = room_floors(5, 3, walled: { "2,0" => "open_air", "2,1" => "open_air" })
    around = passage_of(floors:, size: [5, 3])
    assert_equal 6, around.path_cost([0, 0], [4, 0])
    assert_equal 0, around.path_cost([0, 0], [0, 0])

    closed = passage_of(floors: floors.merge("2,2" => "open_air"), size: [5, 3])
    assert_nil closed.path_cost([0, 0], [4, 0])
  end

  private

  def step_of(passage, from, to, next_diagonal_doubled: false)
    step = passage.step(from, to, next_diagonal_doubled:)
    [step.cost, step.next_diagonal_doubled]
  end

  # A room of floors, some cells turned into open air (the room walls itself from it)
  def room_floors(columns, rows, walled: {})
    (0...columns).to_a.product((0...rows).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }.merge(walled)
  end

  # drawing: edges, blocked, blocked_sides or mode, as the layout writes them
  def passage_of(floors:, size: [2, 2], **drawing)
    layout = MapTemplate::BLANK_LAYOUT.merge("floors" => floors, "mode" => "draw", **drawing.transform_keys(&:to_s))
    MapPassage.new(GameMap.new(columns: size.first, rows: size.last, layout:))
  end
end
