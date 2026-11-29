require "test_helper"

class GameTablesHelperTest < ActionView::TestCase
  test "every cover has the pale tint of the bottom of its card in the light theme" do
    assert_equal GameTable::COVER_IMAGES.sort, GameTablesHelper::COVER_LIGHT_VEILS.keys.sort
    assert_equal "--cover-veil: #cbd9eb", cover_veil_style("citadelle")
  end
end
