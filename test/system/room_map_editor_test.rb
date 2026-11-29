require "application_system_test_case"

# The map editor of the game room: a refresh of the room sent by the server while the game master edits the map (a
# level given, broadcast_refresh_to) waits until the editor closes, rather than closing it and losing its changes
class RoomMapEditorLiveTest < ApplicationSystemTestCase
  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    floors = (0..19).to_a.product((0..14).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 20, rows: 15,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    @game_table.update!(board_game_map: tavern)
    sign_in_as_game_master
  end

  test "a refresh of the room waits while the map is edited, and comes once the editor closes" do
    visit game_table_path(@game_table)
    find("button[aria-label='Éditeur de carte']").click
    assert_selector "[data-room-map-editor-target=editor]"
    page.execute_script("document.body.dataset.testMark = 'before'")
    # Turbo asks before a visit (turbo:before-visit), a moment after the refresh (it gathers the refreshes of a page):
    # whether the editor held it is noted then
    page.execute_script(<<~JS)
      window.addEventListener("turbo:before-visit", (event) => { window.refreshHeld = event.defaultPrevented })
      Turbo.session.refresh(window.location.href)
    JS

    assert_refresh_announced
    assert page.evaluate_script("window.refreshHeld")
    assert_selector "body[data-test-mark=before] [data-editing-map] [data-room-map-editor-target=editor]"
    click_on "Annuler"
    assert_no_selector "body[data-test-mark]"
    assert_no_selector "[data-editing-map]"
  end

  private

  def assert_refresh_announced
    page.document.synchronize do
      raise Capybara::ExpectationNotMet, "no refresh announced" if page.evaluate_script("window.refreshHeld").nil?
    end
  end

  def sign_in_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
