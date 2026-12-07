require "test_helper"

class HomePageHelperTest < ActionView::TestCase
  TemplateWithAGrid = Struct.new(:character_fields)

  test "the board counts in the cells of the template it shows, feet in English" do
    template = TemplateWithAGrid.new({ "grid" => { "cell_length" => 5, "unit" => "ft" } })

    I18n.with_locale(:en) do
      data = home_board_data(template)

      assert_equal 5, data[:home_board_cell_length_value]
      assert_equal "__distance__ ft", JSON.parse(data[:home_board_messages_value])["distance"]
    end
  end

  test "without the template, the board counts in cells of 1,5 m" do
    data = home_board_data(nil)

    assert_in_delta 1.5, data[:home_board_cell_length_value]
    assert_equal "__distance__ m", JSON.parse(data[:home_board_messages_value])["distance"]
  end

  test "the toolbar of the home editor sits at the bottom of its island, not above the panel of a phone" do
    assert_includes HomePageHelper::HOME_EDITOR_TOOLBAR_CLASSES.split, "bottom-3"
    assert_not_includes HomePageHelper::HOME_EDITOR_TOOLBAR_CLASSES, "45dvh"
    assert_not_includes HomePageHelper::HOME_EDITOR_TOOLBAR_CLASSES, "100dvh"
  end
end
