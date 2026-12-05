require "application_system_test_case"

# A panel and a quick sheet of the game room stay open when the server refreshes the room (a player who levels up,
# a gift); only a click outside, their cross or Escape close them (Anthony's rule of 30 November)
class GameRoomPanelsLiveTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: player, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    open_room_as_game_master
  end

  test "a panel stays open when the room is refreshed, and closes on a click outside" do
    find("a[aria-label='Objets']").click
    assert_selector "#game-room-panel-items[data-open]"

    refresh_the_room

    assert_selector "#game-room-panel-items[data-open]"
    find("aside[aria-labelledby=game-room-chat-title]").click
    assert_no_selector "#game-room-panel-items[data-open]"
  end

  test "the quick sheet of a player stays open when the room is refreshed" do
    find("button[data-combat-strip-target=portrait][data-fighter-name='Aria']").click
    assert_selector "[data-combat-strip-target=sheet]:not([hidden])", text: "Aria"

    refresh_the_room

    assert_selector "[data-combat-strip-target=sheet]:not([hidden])", text: "Aria"
  end

  test "Escape closes the open panel first, then asks to leave the game" do
    find("a[aria-label='Objets']").click
    assert_selector "#game-room-panel-items[data-open]"

    # From the panel, which takes the focus: Escape on the <body> would be outside the room
    find("#game-room-panel-items").send_keys(:escape)
    assert_no_selector "#game-room-panel-items[data-open]"
    assert_no_selector "#confirm-dialog[open]"

    find("a[aria-label='Objets']").send_keys(:escape)
    assert_selector "#confirm-dialog[open]", text: "Quitter la partie « La Crypte » ?"
    within("#confirm-dialog") { click_on "Annuler" }
    assert_no_selector "#confirm-dialog[open]"
    assert_current_path game_table_path(@game_table)
  end

  test "Escape closes the quick sheet of a portrait first, even with the focus outside the strip, then asks to leave" do
    find("button[data-combat-strip-target=portrait][data-fighter-name='Aria']").click
    assert_selector "[data-combat-strip-target=sheet]:not([hidden])", text: "Aria"

    # The focus out of the strip, as after a click on the board
    find("a[aria-label='Objets']").send_keys(:escape)
    assert_no_selector "[data-combat-strip-target=sheet]:not([hidden])", text: "Aria"
    assert_no_selector "#confirm-dialog[open]"

    find("a[aria-label='Objets']").send_keys(:escape)
    assert_selector "#confirm-dialog[open]", text: "Quitter la partie « La Crypte » ?"
    within("#confirm-dialog") { click_on "Annuler" }
  end

  private

  # Sent by the server, as when a player levels up; the room rendered again is a new <body> (no mark left on it)
  def refresh_the_room
    page.execute_script("document.body.dataset.beforeRefresh = 'yes'")
    Turbo::StreamsChannel.broadcast_refresh_to(@game_table)
    assert_no_selector "body[data-before-refresh]"
  end

  def open_room_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector "turbo-cable-stream-source[connected]", visible: false, count: 3
  end
end
