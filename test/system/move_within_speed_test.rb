require "application_system_test_case"

# A player's token dragged during the turns (decisions of 3 December): only on its turn, and it stops following the
# pointer once what is left of its moves is spent; the bubble says the distance and what is left. Free outside the
# turns and during the preparation. While it is dragged on its turn, the cells it cannot reach are darkened
class MoveWithinSpeedTest < ApplicationSystemTestCase
  setup do
    User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = speed_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_board
  end

  test "on its turn, the token stops following the pointer once its moves are spent, and the bubble says what is left" do
    start_the_turns(@aria_token)
    open_room_as_player

    press_and_move(from: [1, 1], to: [2, 1])
    assert_selector "[data-room-board-target=moveBubble]", text: "1,5 m · reste 3 m"
    page.driver.browser.action.move_to_location(*screen_point(8, 1)).perform
    assert_selector "[data-room-board-target=moveBubble]", text: "4,5 m · reste 0 m"
    release_pointer

    wait_for_token_at(4, 1)
  end

  test "moves split over the turn: the second drag goes as far as what the first one left" do
    start_the_turns(@aria_token)
    open_room_as_player

    press_and_move(from: [1, 1], to: [2, 1])
    release_pointer
    wait_for_token_at(2, 1)
    assert_selector "#turn-movement-#{@aria_token.id}[data-remaining-cells='2']", text: "3 m sur 4,5 m"

    press_and_move(from: [2, 1], to: [8, 1])
    assert_selector "[data-room-board-target=moveBubble]", text: "3 m · reste 0 m"
    release_pointer

    wait_for_token_at(4, 1)
  end

  test "every second diagonal costs 2 while dragging, as the server counts it" do
    start_the_turns(@aria_token)
    open_room_as_player

    press_and_move(from: [1, 1], to: [6, 6])
    assert_selector "[data-room-board-target=moveBubble]", text: "4,5 m · reste 0 m"
    release_pointer

    wait_for_token_at(3, 3)
  end

  test "on its turn, the cells out of reach are darkened while dragging, diagonals counted as the server does" do
    start_the_turns(@aria_token)
    open_room_as_player

    press_and_move(from: [1, 1], to: [2, 1])
    assert_selector "[data-reach-veil]"
    assert_equal({ [4, 1] => false, [5, 1] => true, [3, 3] => false, [4, 3] => true, [0, 0] => false },
                 [[4, 1], [5, 1], [3, 3], [4, 3], [0, 0]].index_with { |cell| darkened?(*cell) })
    release_pointer

    wait_for_token_at(2, 1)
    assert_no_selector "[data-reach-veil]"
  end

  test "on the turn of another, a player cannot take their token" do
    start_the_turns(@goblin_token)
    open_room_as_player

    press_and_move(from: [1, 1], to: [3, 1])
    assert_no_selector "[data-room-board-target=moveBubble]"
    assert_no_selector "[data-drag-ghost]", visible: :all
    release_pointer
  end

  test "during the preparation, a player's token goes as far as a way leads" do
    @game_table.create_turn_by_turn!(status: :preparing)
    open_room_as_player

    press_and_move(from: [1, 1], to: [8, 1])
    assert_selector "[data-room-board-target=moveBubble]", text: "10,5 m"
    assert_no_selector "[data-room-board-target=moveBubble]", text: "reste"
    # One turn of its speed for information only (data-indicative), never a limit
    assert_selector "[data-reach-veil][data-indicative]", visible: :all
    release_pointer

    wait_for_token_at(8, 1)
  end

  test "out of the turns, the game master dragging a token sees one turn of its speed, for information only" do
    open_room_as("maitre@example.com")

    press_and_move(from: [1, 1], to: [8, 1])
    assert_selector "[data-reach-veil][data-indicative]", visible: :all
    release_pointer

    wait_for_token_at(8, 1)
  end

  private

  def speed_template
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                                   "step" => 0.5, "section" => "Classe" }
    sheet_template.character_fields["grid"] = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    sheet_template.tap(&:save!)
  end

  def build_the_board
    player = User.find_by(username: "joueur")
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                         sheet: { "speed" => 4.5 })
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 8, row: 8, hidden: false)
  end

  def start_the_turns(token)
    @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
  end

  def open_room_as_player
    open_room_as("joueur@example.com")
  end

  def open_room_as(email)
    visit new_user_session_path
    fill_in "user_email", with: email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    assert_selector "#game-room-view-tools button[aria-label='Zoomer']"
  end

  def press_and_move(from:, to:)
    start = screen_point(*from)
    arrival = screen_point(*to)
    page.driver.browser.action.move_to_location(*start).click_and_hold
        .move_to_location(start.first + 10, start.last).move_to_location(*arrival).perform
  end

  def release_pointer
    page.driver.browser.action.release.perform
  end

  def screen_point(column, row)
    board = find("svg[data-room-board-target=map]")
    page.evaluate_script(<<~JS, board.native, column, row).map(&:round)
      (function (board, column, row) {
        const point = new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24).matrixTransform(board.getScreenCTM())
        return [point.x, point.y]
      })(arguments[0], arguments[1], arguments[2])
    JS
  end

  # The veil is filled around the cells reached, a hole on each of them (fill-rule evenodd)
  def darkened?(column, row)
    page.evaluate_script(<<~JS, column, row)
      (function (column, row) {
        const veil = document.querySelector("[data-reach-veil] path")
        return veil.isPointInFill(new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24))
      })(arguments[0], arguments[1])
    JS
  end

  def wait_for_token_at(column, row)
    50.times do
      return if @aria_token.reload.values_at(:column, :row) == [column, row]

      sleep 0.1
    end
    flunk "the token is at #{@aria_token.values_at(:column, :row)}, not at #{[column, row]}"
  end
end
