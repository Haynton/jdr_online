require "application_system_test_case"

class MapEditorBlockedZonesTest < ApplicationSystemTestCase
  include MapEditorBoardActions

  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = game_master.map_templates.create!(name: "Taverne", columns: 10, rows: 10,
                                                layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    sign_in_as_game_master
  end

  test "a map of « Mes cartes » gets its blocked cells and walls from Construire, under Nature" do
    open_editor
    open_blocked_zones

    find("#map-editor-panel-build button[data-tool-kind=side_blocker]", text: "Mur bloquant").click
    click_near_the_right_side_of(3, 3)
    wait_for_saved_layout { |layout| layout["blocked_sides"] == ["3,3|4,3"] }
    # The same red line as the walls of the rooms; a room on every cell has none of its own here
    painted_wall = "[data-map-editor-target=drawing] path[stroke-linecap=round][stroke-opacity='0.75']"
    assert_selector painted_wall, count: 1, visible: :all

    find("#map-editor-panel-build button[data-tool-kind=blocker]", text: "Case bloquante").click
    click_board_cell(6, 6)
    wait_for_saved_layout { |layout| layout["blocked"] == ["6,6"] }
  end

  test "a blocked wall clicked again in the same stroke goes away" do
    @tavern.update!(layout: @tavern.layout.merge("blocked_sides" => ["3,3|4,3"]))
    open_editor
    open_blocked_zones

    find("#map-editor-panel-build button[data-tool-kind=side_blocker]").click
    click_near_the_right_side_of(3, 3)

    wait_for_saved_layout { |layout| layout["blocked_sides"].nil? }
  end

  test "on a map played on a picture, the blocked zones stay offered under the settings of the picture" do
    @tavern.picture.attach(io: file_fixture("wide.jpg").open, filename: "wide.jpg")
    @tavern.update!(layout: @tavern.layout.merge("mode" => "picture"))
    open_editor
    assert_selector "[data-map-editor-target=drawingPanel]", visible: :hidden
    open_blocked_zones

    find("#map-editor-panel-build button[data-tool-kind=side_blocker]").click
    click_near_the_right_side_of(3, 3)

    wait_for_saved_layout { |layout| layout["blocked_sides"] == ["3,3|4,3"] }
  end

  private

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  # The help opens by itself on a first visit: Escape closes it
  def open_editor
    visit edit_map_template_path(@tavern)
    wait_for_controller("[data-controller~=map-editor]", "map-editor")
    find("body").send_keys(:escape)
    assert_no_selector "#map-editor-help"
  end

  def open_blocked_zones
    find("#map-editor-panel-build summary", text: /zones bloquantes/i).click
  end

  # Two units inside the cell: the side nearest to the pointer is the one the tool takes
  def click_near_the_right_side_of(column, row)
    point = page.evaluate_script(<<~JS, find(board_selector).native, column, row)
      (function (board, column, row) {
        const point = new DOMPoint((column + 1) * 24 - 2, (row + 0.5) * 24).matrixTransform(board.getScreenCTM())
        return [point.x, point.y]
      })(arguments[0], arguments[1], arguments[2])
    JS
    page.driver.browser.action.move_to_location(*point.map(&:round)).click.perform
  end

  def wait_for_saved_layout
    50.times do
      return if yield(@tavern.reload.layout)

      sleep 0.1
    end
    flunk "the layout was not saved as expected: #{@tavern.layout.slice('blocked', 'blocked_sides')}"
  end
end
