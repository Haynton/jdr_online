require "application_system_test_case"

# A panel and the window of a character in the game room stay open when the server refreshes the room (a player who levels up,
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

  test "a heavy panel is loaded once opened, not with the room" do
    assert_no_selector "#game-room-item-search", visible: :all

    find("a[aria-label='Objets']").click

    assert_selector "#game-room-panel-items[data-open] #game-room-item-search"
    assert_selector "#game-room-panel-items button[data-action='item-gift#open']", minimum: 1
  end

  test "the window « Donner » gives to several at once, then closes, the panel « Objets » and the room left as they are" do
    @game_table.characters.create!(kind: :monster, name: "Gobelin")
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    page.execute_script("document.body.dataset.beforeGift = 'yes'")
    find("a[aria-label='Objets']").click
    first("#game-room-panel-items button[data-action='item-gift#open']").click

    within("#game-room-panel-items dialog[open]") do
      find("label", text: "Aria").click
      find("label", text: "Gobelin").click
      click_on "Donner"
    end
    assert_selector "[role=status]", text: "à chacun : Aria et Gobelin", count: 1

    assert_no_selector "#game-room-panel-items dialog[open]"
    assert_selector "body[data-before-gift] #game-room-panel-items[data-open]"
    assert_equal [1, 1], %w[Aria Gobelin].map { |name| Character.find_by!(name:).inventory_items.count }
  end

  test "« Tous les joueurs » ticks every player of the window « Donner », then unticks them, never a creature" do
    User.create!(email: "bran@example.com", username: "bran", password: TEST_PASSWORD, locale: "fr")
        .then { |user| @game_table.participations.create!(user:, role: :player) }
        .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Bran")
    @game_table.characters.create!(kind: :monster, name: "Gobelin")
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    find("a[aria-label='Objets']").click
    first("#game-room-panel-items button[data-action='item-gift#open']").click

    within("#game-room-panel-items dialog[open]") do
      click_on "Tous les joueurs"
      assert_selector "button[aria-pressed=true]", text: "Tous les joueurs"
      assert_selector "label:has(input:checked)", count: 2
      %w[Aria Bran].each { |name| assert_selector "label:has(input:checked)", text: name }
      assert_selector "label:has(input:not(:checked))", text: "Gobelin"
      click_on "Tous les joueurs"
      assert_no_selector "label:has(input:checked)"
    end
  end

  test "the window of a player's character stays open, on its tab, when the room is refreshed" do
    find("button[data-combat-strip-target=portrait][data-fighter-name='Aria']").click
    within("#character-sheet-dialog[open]") { click_on "Détails" }
    assert_selector "#character-sheet-dialog [role=tab][aria-selected=true]", text: "Détails"

    refresh_the_room

    assert_selector "#character-sheet-dialog[open] h2", text: "Aria"
    assert_selector "#character-sheet-dialog [role=tab][aria-selected=true]", text: "Détails"
    assert page.evaluate_script("document.getElementById('character-sheet-dialog').matches(':modal')")
  end

  test "the inventory of a player's window stays where it was scrolled after the game master acts on an item" do
    aria = Character.find_by!(name: "Aria")
    30.times { |index| aria.inventory_items.create!(key: "torch-#{index}", name: "Torche #{index + 10}", quantity: 1) }
    find("button[data-combat-strip-target=portrait][data-fighter-name='Aria']").click
    within("#character-sheet-dialog[open]") { find("[role=tab]", text: "Inventaire").click }
    page.execute_script("document.getElementById('character-window-panel-inventory').scrollTop = 600")

    last_line = find("#character-window-panel-inventory li", text: "Torche 39")
    last_line.find("button[aria-label='Ajouter un exemplaire de Torche 39']").click

    assert_selector "#character-window-panel-inventory li", text: /Torche 39\s*2/
    assert_operator page.evaluate_script("document.getElementById('character-window-panel-inventory').scrollTop"), :>, 500
    assert_selector "#character-sheet-dialog[open]"
  end

  test "a receiver picked at the bottom of a long list leaves the window « Donner » where it was" do
    12.times { |index| @game_table.characters.create!(kind: :monster, name: "Gobelin #{index + 1}") }
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    find("a[aria-label='Objets']").click
    first("#game-room-panel-items button[data-action='item-gift#open']").click

    within("#game-room-panel-items dialog[open]") { find("label", text: "Gobelin 12").click }

    assert_selector "#game-room-panel-items dialog[open] label:has(input:checked)", text: "Gobelin 12"
    assert_equal 0, page.evaluate_script("document.querySelector('#game-room-panel-items dialog[open]').scrollTop")
  end

  test "a player who joins and brings a character shows in the room of the game master, which never reloads" do
    page.execute_script("document.body.dataset.beforeArrival = 'yes'")
    newcomer = User.create!(email: "bran@example.com", username: "bran", password: TEST_PASSWORD, locale: "fr")
    participation = @game_table.participations.create!(user: newcomer, role: :player)
    assert_selector "#game-room-video-places [data-video-identity='participation-#{participation.id}']"

    character = participation.create_character!(game_table: @game_table, kind: :pc, status: :draft, name: "Bran")
    character.update!(status: :complete)
    assert_selector "button[data-combat-strip-target=portrait][data-fighter-name='Bran']"
    assert_selector "body[data-before-arrival]"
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

  test "a table renamed shows in the room, which never reloads" do
    page.execute_script("document.body.dataset.beforeRename = 'yes'")

    @game_table.update!(name: "La Crypte oubliée", locale: "fr")

    assert_selector "#game-room-name", text: "La Crypte oubliée", visible: :all
    find("a[aria-label='Objets']").send_keys(:escape)
    assert_selector "#confirm-dialog[open]", text: "Quitter la partie « La Crypte oubliée » ?"
    within("#confirm-dialog") { click_on "Annuler" }
    assert_selector "body[data-before-rename]"
  end

  test "Escape closes the window of a portrait first, then asks to leave" do
    find("button[data-combat-strip-target=portrait][data-fighter-name='Aria']").click
    assert_selector "#character-sheet-dialog[open] h2", text: "Aria"

    find("#character-sheet-dialog").send_keys(:escape)
    assert_no_selector "#character-sheet-dialog[open]"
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
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end
end
