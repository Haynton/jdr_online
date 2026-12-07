require "application_system_test_case"

# Several people act on the board at the same moment (the game master and two players): each page sends its request
# without waiting for the others, through the real code of the page (a drop slides 100 ms, its answer is drawn after
# it). Once the answers and the messages of the table are in, every page draws what the database holds, as its viewer
# sees it: the game master every token, a player the shown ones and the hidden ones of their own character
class BoardSimultaneousActionsTest < ApplicationSystemTestCase
  SESSIONS = { game_master: "maitre", aria: "joueur", brune: "joueuse" }.freeze

  # Each request of the server on its own connection to the database, as in production: in a transactional test, they
  # all share the connection of the test, and a lock taken by a request holds nothing against another. The test
  # database is emptied after each test instead
  self.use_transactional_tests = false

  # Once the rooms are closed (ApplicationSystemTestCase): emptied before, their presence wrote the beat again
  # (CableHeartbeat), kept for the next tests of the process
  def teardown_fixtures
    super
    connection = ActiveRecord::Base.connection
    connection.truncate_tables(*(connection.tables - %w[schema_migrations ar_internal_metadata]))
  end

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: create_user("maitre"), role: :game_master)
    @aria = create_player_character("joueur", "Aria")
    @brune = create_player_character("joueuse", "Brune")
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: open_layout)
    BoardMapChanger.new(@game_table, @tavern).call
    @aria_token = @tavern.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)
    @brune_token = @tavern.board_tokens.create!(character: @brune, column: 1, row: 3, hidden: false)
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @goblin_token = @tavern.board_tokens.create!(character: goblin, column: 5, row: 6, hidden: false)
    @lurker_token = @tavern.board_tokens.create!(character: creature_like(goblin), column: 8, row: 8, hidden: true)
    SESSIONS.each { |session, username| using_session(session) { open_room_as(username) } }
  end

  test "the game master and the player drop the same token at the same moment, several times" do
    [[[4, 1], [6, 1]], [[7, 1], [2, 1]], [[3, 1], [8, 1]], [[5, 1], [5, 2]]].each do |player_cell, game_master_cell|
      drop(:aria, @aria_token, player_cell)
      drop(:game_master, @aria_token, game_master_cell)
      assert_every_page_draws_the_board
    end
  end

  test "the same token dropped by the game master first, then by the player, several times" do
    [[[6, 1], [4, 1]], [[2, 1], [7, 1]]].each do |game_master_cell, player_cell|
      drop(:game_master, @aria_token, game_master_cell)
      drop(:aria, @aria_token, player_cell)
      assert_every_page_draws_the_board
    end
  end

  test "everyone moves a token of their own at the same moment" do
    rounds = [[[3, 1], [3, 3], [6, 6]], [[6, 1], [6, 3], [2, 6]], [[2, 1], [2, 3], [7, 5]]]
    rounds.each do |aria_cell, brune_cell, goblin_cell|
      drop(:aria, @aria_token, aria_cell)
      drop(:brune, @brune_token, brune_cell)
      drop(:game_master, @goblin_token, goblin_cell)
      assert_every_page_draws_the_board
    end
  end

  test "two tokens dropped on the same cell at the same moment: one gets it, the other is drawn back" do
    drop(:aria, @aria_token, [4, 2])
    drop(:brune, @brune_token, [4, 2])
    assert_every_page_draws_the_board

    drop(:game_master, @goblin_token, [6, 2])
    drop(:aria, @aria_token, [6, 2])
    assert_every_page_draws_the_board
  end

  test "a player moves many times in a row while the game master moves the same token" do
    [[2, 1], [3, 1], [4, 1]].each { |cell| drop(:aria, @aria_token, cell) }
    drop(:game_master, @aria_token, [9, 1])
    [[5, 1], [6, 1]].each { |cell| drop(:aria, @aria_token, cell) }
    assert_every_page_draws_the_board
  end

  test "the game master hides and shows tokens while the players move" do
    drop(:aria, @aria_token, [4, 1])
    send_from(:game_master, :patch, board_token_path(@aria_token), hidden: true)
    drop(:brune, @brune_token, [4, 3])
    send_from(:game_master, :patch, board_token_path(@lurker_token), hidden: false)
    assert_every_page_draws_the_board

    drop(:aria, @aria_token, [6, 1])
    send_from(:game_master, :patch, board_token_path(@aria_token), hidden: false)
    send_from(:game_master, :patch, board_token_path(@goblin_token), hidden: true)
    assert_every_page_draws_the_board
  end

  test "the game master renames and takes away tokens while the players move" do
    drop(:brune, @brune_token, [5, 3])
    send_from(:game_master, :patch, board_token_path(@goblin_token), name: "Chef")
    drop(:aria, @aria_token, [5, 1])
    send_from(:game_master, :delete, board_token_path(@lurker_token))
    assert_every_page_draws_the_board
  end

  test "the game master changes the size of the grid (the whole board drawn again) while the players move" do
    drop(:aria, @aria_token, [4, 1])
    send_from(:game_master, :patch, layout_path, layout: @tavern.reload.layout.to_json, columns: 12, rows: 12)
    drop(:brune, @brune_token, [4, 3])
    assert_every_page_draws_the_board
    assert_every_page_draws_rows(12)

    drop(:brune, @brune_token, [7, 3])
    send_from(:game_master, :patch, layout_path, layout: @tavern.reload.layout.to_json, columns: 14, rows: 14)
    drop(:aria, @aria_token, [7, 1])
    assert_every_page_draws_the_board
    assert_every_page_draws_rows(14)
  end

  test "the game master clears the board while the players move" do
    drop(:aria, @aria_token, [4, 1])
    drop(:brune, @brune_token, [4, 3])
    send_from(:game_master, :post, game_table_board_clearing_path(@game_table))
    assert_board_cleared
    assert_every_page_draws_the_board
  end

  private

  # Everything at once, on a map of open floor
  def open_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def board_token_path(token)
    game_table_board_token_path(@game_table, token)
  end

  def layout_path
    game_table_board_map_layout_path(@game_table)
  end

  # The token dropped on a cell by the page itself (room_board_controller.js#dropToken): its slide, its request, its
  # answer drawn after the slide or the token sent back; not waited for
  def drop(session, token, (column, row))
    using_session(session) do
      page.execute_script(<<~JS, token.id, column, row)
        const [tokenId, column, row] = arguments
        const board = document.querySelector("[data-controller~='room-board']")
        const controller = window.Stimulus.getControllerForElementAndIdentifier(board, "room-board")
        const token = controller.tokenData(String(tokenId))
        if (!token) return
        controller.tokenDrag = { token, pointerId: 999, started: true, start: [token.column, token.row],
                                 cell: [column, row], passage: controller.passageForMoves(token) }
        controller.dropToken({ pointerId: 999 })
      JS
    end
  end

  # A request of the page (a menu of a token, « Terminer », « Vider le plateau »), its answer drawn as the page does;
  # not waited for
  def send_from(session, method, path, fields = {})
    using_session(session) do
      page.execute_script(<<~JS, method.to_s.upcase, path, fields)
        const [method, path, fields] = arguments
        const body = new FormData()
        Object.entries(fields).forEach(([name, value]) => body.append(name, value))
        const headers = { Accept: "text/vnd.turbo-stream.html",
                          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content ?? "" }
        fetch(path, { method, body, headers }).then(async (response) => {
          if (response.ok) window.Turbo.renderStreamMessage(await response.text())
        })
      JS
    end
  end

  # Read again until it holds, or fail with what each page draws: a wrong place left on a page never goes away
  def assert_every_page_draws_the_board
    SESSIONS.each_key do |session|
      expected = drawn = nil
      using_session(session) do
        80.times do
          expected = expected_board_of(session)
          drawn = drawn_board
          break if drawn == expected

          sleep 0.1
        end
      end
      listed = using_session(session) { listed_board }
      assert_equal expected, drawn, "the page of #{session} draws the tokens elsewhere (its lists: #{listed})"
    end
  end

  # The clearing is not waited for by send_from: under load, the pages still drew the tokens of before, held by the
  # database, and the count was read before the request came in
  def assert_board_cleared
    80.times do
      break if @tavern.board_tokens.none?

      sleep 0.1
    end
    assert_equal 0, @tavern.board_tokens.count
  end

  # The height of the board: its width is reframed by the zoom to fit the window
  def assert_every_page_draws_rows(rows)
    SESSIONS.each_key do |session|
      using_session(session) do
        assert_selector "svg[data-room-board-target=map][viewBox$=' #{rows * 24}']", visible: :all
      end
    end
  end

  # { token id => [column, row, hidden] } as the viewer of the page sees the tokens in the database
  def expected_board_of(session)
    tokens = @tavern.board_tokens.reload
    unless session == :game_master
      own_character = session == :aria ? @aria : @brune
      tokens = tokens.select { |token| !token.hidden? || token.character_id == own_character.id }
    end
    tokens.to_h { |token| [token.id, [token.column, token.row, token.hidden?]] }
  end

  # The same, read from the tokens drawn on the page: the cell under the centre of each drawing
  def drawn_board
    page.evaluate_script(<<~JS).transform_keys(&:to_i)
      Object.fromEntries(Array.from(document.querySelectorAll("[data-board-tokens-layer] > [data-board-token-id]"))
        .map((group) => {
          const box = group.firstElementChild.getBBox()
          const column = Math.floor((box.x + box.width / 2) / 24)
          const row = Math.floor((box.y + box.height / 2) / 24)
          return [group.dataset.boardTokenId, [column, row, group.dataset.hidden === "true"]]
        }))
    JS
  end

  def listed_board
    page.evaluate_script(<<~JS)
      Array.from(document.querySelectorAll("[data-room-board-target=tokens]")).map((list) => [list.id,
        list.dataset.tokensVersion, JSON.parse(list.dataset.tokens).map((token) => [token.id, token.column, token.row])])
    JS
  end

  def create_player_character(username, name)
    @game_table.participations.create!(user: create_user(username), role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name:)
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
    delay_each_message_at_random
  end

  # As on a real network, with Solid Cable checking for messages every 100 ms: each answer and message of the table is
  # drawn after a random wait, so that they come in any order, a newer one often before an older one
  def delay_each_message_at_random
    page.execute_script(<<~JS)
      document.addEventListener("turbo:before-stream-render", (event) => {
        const render = event.detail.render
        event.detail.render = async (stream) => {
          await new Promise((resolve) => setTimeout(resolve, Math.random() * 150))
          await render(stream)
        }
      })
    JS
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
