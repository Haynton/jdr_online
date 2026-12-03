require "application_system_test_case"

# The quick sheet of the fighter whose turn it is, for the game master (decision of 3 December): it opens by itself at
# each turn, stays open when he clicks the board, gives way to another sheet opened from its portrait and comes back
# when that one closes; « Réduire » hides it until the next turn
class TurnSheetTest < ApplicationSystemTestCase
  setup do
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    tavern.board_tokens.create!(character: aria, column: 2, row: 2, hidden: false)
    tavern.board_tokens.create!(character: goblin, column: 7, row: 7, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
    TurnByTurns::Ready.new(@game_table.reload).call
  end

  test "the sheet of the turn opens by itself and stays open when the game master clicks the board" do
    open_room_as_game_master

    assert_selector "section[data-turn-sheet]", text: "Aria"
    page.driver.browser.action.move_to_location(500, 300).click.perform

    assert_selector "section[data-turn-sheet]", text: "Aria"
  end

  test "another sheet goes in front, and the sheet of the turn comes back when it closes" do
    open_room_as_game_master

    goblin_portrait = find("button[data-combat-strip-target=portrait][aria-label*=Gobelin]")
    goblin_portrait.click
    assert_selector "section[data-combat-strip-target=sheet]:not([data-turn-sheet])", text: "Gobelin"
    assert_no_selector "section[data-turn-sheet]"

    goblin_portrait.send_keys(:escape)
    assert_selector "section[data-turn-sheet]", text: "Aria"
  end

  test "a click on the board closes another sheet, and the sheet of the turn comes back" do
    open_room_as_game_master

    find("button[data-combat-strip-target=portrait][aria-label*=Gobelin]").click
    assert_selector "section[data-combat-strip-target=sheet]:not([data-turn-sheet])", text: "Gobelin"
    page.driver.browser.action.move_to_location(500, 300).click.perform

    assert_no_selector "section[data-combat-strip-target=sheet]:not([data-turn-sheet])", text: "Gobelin"
    assert_selector "section[data-turn-sheet]", text: "Aria"
  end

  test "« Réduire » hides the sheet of the turn until the next turn, which opens its own" do
    open_room_as_game_master

    within("section[data-turn-sheet]") { click_on "Réduire" }
    assert_no_selector "section[data-turn-sheet]"
    visit game_table_path(@game_table)
    wait_for_controller("#game-room-combat-strip", "combat-strip")
    assert_no_selector "section[data-turn-sheet]"

    click_on "Tour suivant"
    assert_selector "section[data-turn-sheet]", text: "Gobelin"
  end

  private

  def open_room_as_game_master
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    wait_for_controller("#game-room-combat-strip", "combat-strip")
  end
end
