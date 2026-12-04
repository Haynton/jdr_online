require "application_system_test_case"

# The map editor of the game room: with no tool in hand, an object put is dragged elsewhere (Julien's request)
class RoomMapEditorObjectsTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    floors = (0..19).to_a.product((0..14).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    objects = [{ "key" => "long_table", "column" => 1, "row" => 1, "rotation" => 0 }]
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 20, rows: 15,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors,
                                                                                    "objects" => objects))
    @game_table.update!(board_game_map: @tavern)
    sign_in_as_game_master
  end

  test "with no tool in hand, an object put is dragged elsewhere, kept at « Terminer »" do
    open_map_editor

    drag_on_map(from: [2, 1], to: [5, 6])

    assert_edited_object_at([4, 6])
    click_on "Terminer"
    assert_no_selector "[data-editing-map]"
    assert_equal [4, 6], @tavern.reload.layout["objects"].first.values_at("column", "row")
  end

  test "with no tool in hand, an open hand over an object put shows it can be dragged" do
    open_map_editor

    hover_map_cell(2, 1)
    assert_map_cursor "grab"
    hover_map_cell(6, 6)
    assert_map_cursor ""
  end

  test "an undo gives the object back to its place, and the open hand follows it under a still pointer" do
    open_map_editor
    drag_on_map(from: [2, 1], to: [5, 6])
    assert_edited_object_at([4, 6])
    assert_map_cursor "grab"

    # Sent as the page reads it: a key sent by Selenium follows the keyboard of the machine (« w » in AZERTY)
    page.execute_script("window.dispatchEvent(new KeyboardEvent('keydown', { key: 'z', ctrlKey: true }))")

    assert_edited_object_at([1, 1])
    assert_map_cursor ""
  end

  private

  def open_map_editor
    visit game_table_path(@game_table)
    # The stream of the table, the one of the game master, and the personal one
    assert_selector "turbo-cable-stream-source[connected]", visible: false, count: 3
    wait_for_controller("[data-controller~=room-map-editor]", "room-map-editor")
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-editing-map]"
  end

  def hover_map_cell(column, row)
    page.driver.browser.action.move_to_location(*map_cell_point(column, row)).perform
  end

  def assert_map_cursor(cursor)
    page.document.synchronize do
      shown = page.evaluate_script("document.querySelector('[data-room-map-editor-target=map]').style.cursor")
      raise Capybara::ExpectationNotMet, "cursor #{shown.inspect}, #{cursor.inspect} expected" unless shown == cursor
    end
  end

  def assert_edited_object_at(cell)
    page.document.synchronize do
      layout = JSON.parse(find("[data-room-map-editor-target=map]", visible: :all)["data-map-preview-layout-value"])
      edited = layout["objects"].first.values_at("column", "row")
      raise Capybara::ExpectationNotMet, "the object is at #{edited}, #{cell} expected" unless edited == cell
    end
  end

  def drag_on_map(from:, to:)
    start_x, start_y = map_cell_point(*from)
    end_x, end_y = map_cell_point(*to)
    page.driver.browser.action.move_to_location(start_x, start_y).click_and_hold
        .move_to_location(start_x + 4, start_y + 4).move_to_location(end_x, end_y).release.perform
  end

  def map_cell_point(column, row)
    map = find("[data-room-map-editor-target=map]")
    point = page.evaluate_script(<<~JS, map.native, column, row)
      (function (map, column, row) {
        const point = new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24).matrixTransform(map.getScreenCTM())
        return [point.x, point.y]
      })(arguments[0], arguments[1], arguments[2])
    JS
    point.map(&:round)
  end

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
