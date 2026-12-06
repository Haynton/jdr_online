require "application_system_test_case"

# map_editor/passage.js, shown in the editor while the blocked zones are painted, finds the same sides as MapPassage,
# which the server reads: on the maps ready to use, and on a map with walls, a low wall and a door put by hand
class MapPassageTwinTest < ApplicationSystemTestCase
  HAND_WALLS = { "columns" => 4, "rows" => 2,
                 "layout" => { "floors" => { "0,0" => "room", "1,0" => "room", "2,0" => "room", "3,0" => "room",
                                             "0,1" => "room", "1,1" => "room", "2,1" => "stone", "3,1" => "room" },
                               "edges" => { "0,0|1,0" => "wall", "1,0|2,0" => "low_wall", "2,0|3,0" => "door",
                                            "0,1|1,1" => "stone_wall", "1,0|1,1" => "door" } } }.freeze

  test "the page and the server block the same sides" do
    visit new_user_session_path
    maps = MapPresets.all.map do |preset|
      { "columns" => preset.columns, "rows" => preset.rows, "layout" => preset.layout }
    end

    (maps + [HAND_WALLS]).each do |map|
      server_sides = MapPassage.new(GameMap.new(columns: map["columns"], rows: map["rows"],
                                                layout: map["layout"])).blocked_sides

      assert_equal server_sides, page_sides(map)
    end
  end

  private

  def page_sides(map)
    page.evaluate_async_script(<<~JS, map.to_json)
      const [mapJson, done] = arguments
      const map = JSON.parse(mapJson)
      Promise.all([import("map_editor/passage"), import("map_editor/square_grid")]).then(([passage, squareGrid]) => {
        const grid = new squareGrid.default(map.columns, map.rows)
        const floors = new Map(Object.entries(map.layout.floors ?? {}))
        const edges = new Map(Object.entries(map.layout.edges ?? {}))
        const { sides } = passage.naturalBlocks({ grid, floors, edges })
        done(sides.map(({ column, row, sideIndex }) => {
          const [neighbourColumn, neighbourRow] = grid.neighbours(column, row)[sideIndex]
          return squareGrid.sideKey([column, row], [neighbourColumn, neighbourRow])
        }).sort())
      })
    JS
  end
end
