require "application_system_test_case"

class MapEditorMoveObjectTest < ApplicationSystemTestCase
  include MapEditorBoardActions

  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    objects = [{ "key" => "long_table", "column" => 1, "row" => 1, "rotation" => 0 }]
    @tavern = game_master.map_templates.create!(name: "Taverne", columns: 10, rows: 10,
                                                layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors,
                                                                                        "objects" => objects))
    sign_in_as_game_master
  end

  test "escape closes the help first, then puts the tool down" do
    open_editor
    assert_selector "#map-editor-help"

    find("body").send_keys(:escape)

    assert_no_selector "#map-editor-help"
    assert_selector "[data-map-editor-target=tool][aria-pressed=true]", visible: :all

    find("body").send_keys(:escape)

    assert_no_selector "[data-map-editor-target=tool][aria-pressed=true]", visible: :all
  end

  test "with no tool in hand, an object put is dragged elsewhere, keeping the cell it was taken by" do
    open_editor
    put_tool_down

    drag_on_board(from: [2, 1], to: [5, 6])

    wait_for_saved_object { |placed_object| placed_object.values_at("column", "row") == [4, 6] }
    assert_equal 0, @tavern.layout["objects"].first["rotation"]
    assert_board_cursor "grab"
  end

  test "an open hand over an object put, gone with it when it is taken away under a still pointer" do
    open_editor
    put_tool_down
    hover_board_cell(2, 1)
    assert_board_cursor "grab"

    find("body").send_keys(:delete)

    assert_board_cursor ""
    wait_for_saved_object(&:nil?)
  end

  test "delete right after a drag takes away what was dropped, under the pointer" do
    open_editor
    put_tool_down
    drag_on_board(from: [2, 1], to: [5, 6])
    wait_for_saved_object { |placed_object| placed_object.values_at("column", "row") == [4, 6] }

    find("body").send_keys(:delete)

    wait_for_saved_object(&:nil?)
  end

  test "delete while something is dragged does nothing: the object is put down at the release" do
    open_editor
    put_tool_down
    hover_board_cell(2, 1)

    drag_on_board(from: [2, 1], to: [3, 1], while_held: :delete)

    wait_for_saved_object { |placed_object| placed_object&.values_at("column", "row") == [2, 1] }
  end

  test "delete does nothing while the hand is in hand, and works again once it is left, the pointer still" do
    open_editor
    hover_board_cell(2, 1)
    # Sent as the page reads it: a key sent by Selenium follows the keyboard of the machine
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'h' }))")
    assert_selector "[data-map-editor-target=tool][data-tool-kind=hand][aria-pressed=true]", visible: :all

    find("body").send_keys(:delete)

    # Taken away in the page at once, the figures of the bar following
    assert_selector "[data-map-editor-target=figures]", text: "1 objet"
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'h' }))")
    find("body").send_keys(:delete)
    assert_selector "[data-map-editor-target=figures]", text: "0 objet"
  end

  test "an object is never dragged onto another one" do
    @tavern.update!(layout: @tavern.layout.merge("objects" => @tavern.layout["objects"] +
                                                   [{ "key" => "chair", "column" => 1, "row" => 5, "rotation" => 0 }]))
    open_editor
    put_tool_down

    drag_on_board(from: [1, 5], to: [2, 1])
    drag_on_board(from: [1, 5], to: [1, 7])

    wait_for_saved_object(1) { |placed_object| placed_object.values_at("column", "row") == [1, 7] }
  end

  private

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  def open_editor
    visit edit_map_template_path(@tavern)
    wait_for_controller("[data-controller~=map-editor]", "map-editor")
  end

  # The help opens by itself on a first visit: the first Escape closes it
  def put_tool_down
    find("body").send_keys(:escape)
    assert_no_selector "#map-editor-help"
    find("body").send_keys(:escape)
    assert_no_selector "[data-map-editor-target=tool][aria-pressed=true]", visible: :all
  end

  def wait_for_saved_object(index = 0)
    50.times do
      return if yield(@tavern.reload.layout["objects"][index])

      sleep 0.1
    end
    flunk "the object was not saved as expected: #{@tavern.layout['objects']}"
  end
end
