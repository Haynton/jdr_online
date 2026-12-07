require "test_helper"

module GameTables
  class MapDialogHelperTest < ActionView::TestCase
    test "the pill of the blocked zones counts the cells and the walls painted, only when there are some" do
      layout = MapTemplate::BLANK_LAYOUT.merge("blocked" => %w[1,1 2,2], "blocked_sides" => ["0,0|1,0"])

      assert_equal({ blocked: 3 }, game_map_setup_counts(GameMap.new(layout:)))
      assert_empty game_map_setup_counts(GameMap.new(layout: MapTemplate::BLANK_LAYOUT))
    end
  end
end
