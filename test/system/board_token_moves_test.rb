require "application_system_test_case"

# A token dragged on the board with the mouse: it follows the pointer step by step, a wall stops a player's token, a
# bubble says the distance in the length of a cell of the template; the others see the new place once it is dropped
class BoardTokenMovesLiveTest < ApplicationSystemTestCase
  setup do
    create_user("maitre")
    player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(character_fields: sheet_template.character_fields.merge(
      "grid" => { "cell_length" => 1.5, "unit" => "m" }
    ))
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: walled_layout)
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
  end

  test "a player drags their character, sees the distance, and the game master sees it arrive" do
    using_session(:game_master) { open_room_as("maitre") }
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    assert_selector "[data-room-board-target=moveBubble]", text: "3 m"
    assert_selector "[data-drag-ghost]:not([transform])", visible: :all, count: 1
    release_pointer

    assert_no_selector "[data-room-board-target=moveBubble]"
    assert_no_selector "[data-drag-ghost]", visible: :all
    wait_for_token_at(3, 1)
    using_session(:game_master) do
      assert_selector "#game-room-board-game-master [data-board-token-id='#{@aria_token.id}']", visible: :all
      assert_token_shown_at([3, 1], "#game-room-board-tokens-game-master")
      assert_selector "#game-room-board-game-master [data-walk-trails] polyline", visible: :all, count: 1
      assert_selector "#game-room-board-game-master [data-walk-trails] text", text: "3 m", visible: :all
    end
    assert_no_selector "[data-walk-trails]", visible: :all
  end

  test "far away then back near the start, the distance is the one from the start, not the whole way of the pointer" do
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [4, 8])
    page.driver.browser.action.move_to_location(*screen_point(2, 1)).perform
    assert_selector "[data-room-board-target=moveBubble]", text: "1,5 m"
    release_pointer

    wait_for_token_at(2, 1)
  end

  test "once around a wall, the pointer brought back across it leaves the token on its side of the wall" do
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [4, 6])
    [[6, 6], [6, 1], [3, 1]].each { |cell| page.driver.browser.action.move_to_location(*screen_point(*cell)).perform }
    release_pointer

    wait_for_token_at(6, 1)
  end

  test "dragged straight at a wall, a player's token stops just before it" do
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [8, 1])
    release_pointer

    wait_for_token_at(4, 1)
  end

  test "Escape, or the token moved by someone else meanwhile, ends a drag and puts the token back" do
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    find("body").send_keys(:escape)
    assert_no_selector "[data-room-board-target=moveBubble]"
    assert_no_selector "[data-drag-ghost]", visible: :all
    release_pointer
    assert_equal [1, 1], @aria_token.reload.values_at(:column, :row)

    press_and_move(from: [1, 1], to: [3, 1])
    assert_selector "[data-drag-ghost]", visible: :all
    @aria_token.update!(column: 0, row: 0)
    BoardTokensSender.new(@game_table).call([@aria_token.character])
    assert_no_selector "[data-drag-ghost]", visible: :all
    release_pointer
    assert_equal [0, 0], @aria_token.reload.values_at(:column, :row)
  end

  test "the token follows the pointer between two cells, then lands on the cell under its centre" do
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3.25, 1])
    assert_selector "[data-room-board-target=moveBubble]", text: "3 m"
    shift_x, shift_y = dragged_token_shift
    assert_in_delta 54, shift_x, 1
    assert_in_delta 0, shift_y, 1
    release_pointer

    wait_for_token_at(3, 1)
  end

  test "the game master moves a player's token: the player sees it on its new cell" do
    using_session(:game_master) { open_room_as("maitre") }
    open_room_as("joueur")

    using_session(:game_master) do
      press_and_move(from: [1, 1], to: [3, 3])
      release_pointer
    end

    wait_for_token_at(3, 3)
    assert_token_shown_at([3, 3], "#game-room-board-tokens-player")
    assert_selector "[data-board-token-id='#{@aria_token.id}'][data-drawn-as^='[3,3,']", visible: :all
  end

  test "dropped on the cell of an ally, the token walks there and stops on the last free cell before it" do
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: @aria_token.character)
    @aria_token.game_map.board_tokens.create!(character: wolf, column: 3, row: 1, hidden: false)
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    release_pointer

    wait_for_token_at(2, 1)
    assert_token_shown_at([2, 1], "#game-room-board-tokens-player")
  end

  test "dragged towards an NPC it sees, a player's token stops beside it" do
    innkeeper = @game_table.characters.create!(kind: :npc, name: "Aubergiste")
    @aria_token.game_map.board_tokens.create!(character: innkeeper, column: 3, row: 1, hidden: false)
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    release_pointer

    wait_for_token_at(2, 1)
    assert_token_drawn_without_shift
  end

  test "dropped on the cell of a hidden token, the token is drawn on the last free cell of its way" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", visible_to_players: false)
    @aria_token.game_map.board_tokens.create!(character: goblin, column: 3, row: 1, hidden: true)
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    release_pointer

    wait_for_token_at(2, 1)
    assert_token_shown_at([2, 1], "#game-room-board-tokens-player")
    assert_token_drawn_without_shift
  end

  test "taken again before the tokens are drawn again, a dropped token stays on its cell" do
    open_room_as("joueur")
    delay_stream_renders

    press_and_move(from: [1, 1], to: [3, 1])
    release_pointer
    assert_selector "[data-board-token-id='#{@aria_token.id}'][data-settling]", visible: :all
    press_and_move(from: [3, 1], to: [4, 1])
    assert_no_selector "[data-drag-ghost]", visible: :all, wait: 0
    release_pointer

    wait_for_token_at(3, 1)
    assert_token_shown_at([3, 1], "#game-room-board-tokens-player")
    assert_token_drawn_without_shift
  end

  test "a list of the tokens older than the one shown is left aside, unless it is of another map" do
    open_room_as("joueur")
    shown = find("#game-room-board-tokens-player", visible: :all)
    map_id = shown["data-tokens-map-id"]
    version = Integer(shown["data-tokens-version"])

    assert_equal [1, 1], column_and_row_after_tokens_list(map_id:, version: version - 1, column: 6)
    assert_equal [7, 1], column_and_row_after_tokens_list(map_id:, version: version + 1, column: 7)
    assert_equal [8, 1], column_and_row_after_tokens_list(map_id: "0", version: 1, column: 8)
  end

  test "two lists of the tokens received together, the newer first, leave the newer drawn" do
    open_room_as("joueur")
    shown = find("#game-room-board-tokens-player", visible: :all)
    map_id = shown["data-tokens-map-id"]
    version = Integer(shown["data-tokens-version"])

    lists = [{ version: version + 2, column: 7 }, { version: version + 1, column: 6 }]
    assert_equal [7, 1], column_and_row_after_tokens_lists(lists.map { |list| list.merge(map_id:) })
  end

  test "a whole board received late is drawn, but keeps the newer list of the tokens shown" do
    open_room_as("joueur")
    version = Integer(find("#game-room-board-tokens-player", visible: :all)["data-tokens-version"])

    assert_equal ["new", [1, 1]], board_and_aria_after_whole_board(tokens_version: version - 1, column: 6)
    assert_equal ["new", [7, 1]], board_and_aria_after_whole_board(tokens_version: version + 1, column: 7)
  end

  test "the ghost of a token with a picture clips it with an id of its own" do
    picture = file_fixture("map.png").open
    @aria_token.character.avatar.attach(io: picture, filename: "aria.png", content_type: "image/png")
    open_room_as("joueur")

    press_and_move(from: [1, 1], to: [3, 1])
    assert_selector "[data-drag-ghost] clipPath", visible: :all
    clip_ids = page.evaluate_script("Array.from(document.querySelectorAll('clipPath')).map((clip) => clip.id)")
    assert_equal 2, clip_ids.uniq.size
    assert_equal clip_ids.uniq, clip_ids
    release_pointer
  end

  private

  # A room of 10 × 10, open air down column 5 (walled by the room) but on row 6: a way round in the middle of the
  # board, where neither the card of the player (the bottom) nor the cameras (the top) cover it
  def walled_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    ((0..9).to_a - [6]).each { |row| floors["5,#{row}"] = "open_air" }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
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

  def column_and_row_after_tokens_list(map_id:, version:, column:)
    column_and_row_after_tokens_lists([{ map_id:, version:, column: }])
  end

  # Lists like the one shown, Aria put on another column, received together as messages of the table; read once Turbo
  # is done
  def column_and_row_after_tokens_lists(lists)
    page.evaluate_async_script(<<~JS, @aria_token.id, lists)
      const [tokenId, lists, done] = arguments
      const shown = document.getElementById("game-room-board-tokens-player")
      lists.forEach(({ map_id: mapId, version, column }) => {
        const copy = shown.cloneNode()
        const tokens = JSON.parse(shown.dataset.tokens).map((token) => token.id === tokenId ? { ...token, column } : token)
        Object.assign(copy.dataset, { tokens: JSON.stringify(tokens), tokensMapId: mapId, tokensVersion: String(version) })
        window.Turbo.renderStreamMessage(
          `<turbo-stream action="replace" target="${shown.id}"><template>${copy.outerHTML}</template></turbo-stream>`
        )
      })
      setTimeout(() => {
        const now = JSON.parse(document.getElementById(shown.id).dataset.tokens).find((token) => token.id === tokenId)
        done([now.column, now.row])
      }, 300)
    JS
  end

  # A copy of the whole board, marked as new, its list of the tokens with Aria on another column, received as a
  # message of the table (the game master changed the map); read once Turbo is done
  def board_and_aria_after_whole_board(tokens_version:, column:)
    board_id = BoardMapChanger.board_id(game_master: false)
    page.evaluate_async_script(<<~JS, board_id, @aria_token.id, tokens_version, column)
      const [boardId, tokenId, version, column, done] = arguments
      const board = document.getElementById(boardId).cloneNode(true)
      board.dataset.testBoard = "new"
      const list = board.querySelector("#game-room-board-tokens-player")
      const tokens = JSON.parse(list.dataset.tokens).map((token) => token.id === tokenId ? { ...token, column } : token)
      Object.assign(list.dataset, { tokens: JSON.stringify(tokens), tokensVersion: String(version) })
      window.Turbo.renderStreamMessage(
        `<turbo-stream action="replace" target="${boardId}"><template>${board.outerHTML}</template></turbo-stream>`
      )
      setTimeout(() => {
        const shownList = document.getElementById("game-room-board-tokens-player")
        const aria = JSON.parse(shownList.dataset.tokens).find((token) => token.id === tokenId)
        done([document.getElementById(boardId).dataset.testBoard, [aria.column, aria.row]])
      }, 300)
    JS
  end

  # A slow server: the answer and the messages of the table are drawn two seconds late
  def delay_stream_renders
    page.execute_script(<<~JS)
      document.addEventListener("turbo:before-stream-render", (event) => {
        const render = event.detail.render
        event.detail.render = async (stream) => {
          await new Promise((resolve) => setTimeout(resolve, 2000))
          await render(stream)
        }
      })
    JS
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

  # The shift of the dragged token from its cell, in units of the map
  def dragged_token_shift
    page.evaluate_script(<<~JS, @aria_token.id)
      (function (tokenId) {
        const matrix = new DOMMatrix(getComputedStyle(document.querySelector(`[data-board-token-id="${tokenId}"]`)).transform)
        return [matrix.e, matrix.f]
      })(arguments[0])
    JS
  end

  # Drawn again once dropped: a new token, without the shift of the drag
  def assert_token_drawn_without_shift
    assert_no_selector "[data-drag-ghost]", visible: :all
    assert_selector "[data-board-token-id='#{@aria_token.id}']:not([style*=transform])", visible: :all
  end

  def wait_for_token_at(column, row)
    50.times do
      return if @aria_token.reload.values_at(:column, :row) == [column, row]

      sleep 0.1
    end
    flunk "the token is at #{@aria_token.values_at(:column, :row)}, not at #{[column, row]}"
  end

  # Read again until the stream arrives: an element replaced meanwhile gives no attribute (nil) to Capybara
  def assert_token_shown_at(cell, tokens_selector)
    assert_selector tokens_selector, visible: :all do |tokens_element|
      tokens_json = tokens_element["data-tokens"]
      tokens_json && JSON.parse(tokens_json).any? do |token|
        token["id"] == @aria_token.id && token.values_at("column", "row") == cell
      end
    end
  end

  def open_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    # The stream of the table, the one of the game master or of the player, and the personal one
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    assert_selector "#game-room-view-tools button[aria-label='Zoomer']"
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
