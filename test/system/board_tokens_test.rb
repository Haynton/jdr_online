require "application_system_test_case"

class BoardTokensLiveTest < ApplicationSystemTestCase
  include LostLiveMessages

  setup do
    create_user("maitre")
    player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @game_table.characters.create!(kind: :monster, name: "Gobelin", visible_to_players: false)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
  end

  test "a creature put by the game master is hidden, then shown live to the player, then removed" do
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    find("a[aria-label='Personnages']").click
    find("button[aria-label='Placer Gobelin sur la carte']").click
    click_board_at_cell(4, 4)
    assert_no_selector "[data-room-board-target=hint]"

    assert_selector game_master_token("[data-hidden=true]"), visible: :all
    using_session(:player) { assert_no_selector "[data-board-token-id]", visible: :all }

    find(game_master_token, visible: :all).right_click
    within("[data-room-board-target=tokenMenu]") { click_on "Montrer aux joueurs" }

    assert_selector game_master_token("[data-hidden=false]"), visible: :all
    using_session(:player) { assert_selector "[data-board-token-id][data-name=Gobelin]", visible: :all }

    find(game_master_token, visible: :all).right_click
    within("[data-room-board-target=tokenMenu]") { click_on "Retirer du plateau" }

    assert_no_selector game_master_token, visible: :all
    using_session(:player) { assert_no_selector "[data-board-token-id]", visible: :all }
  end

  test "one click puts the token of the creature, once a map: its placer then says so; Escape or Placer again stop" do
    open_room_as("maitre")
    find("a[aria-label='Personnages']").click
    placer = find("button[aria-label='Placer Gobelin sur la carte']")

    # Taken in hand, the creature closes its panel: the map is free (decision of 29 November)
    # Its label follows the pointer, seen only over the map (decision of Anthony, 5 December)
    placer.click
    assert_selector "[data-room-board-target=hint]:not([hidden])", visible: :all
    assert_no_selector "#game-room-panel-npcs[data-open]", visible: :all
    assert_selector "button[aria-label='Placer Gobelin sur la carte'][aria-pressed=true]", visible: :all
    find("body").send_keys(:escape)
    assert_selector "[data-room-board-target=hint][hidden]", visible: :all
    assert_selector "button[aria-label='Placer Gobelin sur la carte'][aria-pressed=false]", visible: :all

    # Placer again, from the panel opened again, lets it go
    find("a[aria-label='Personnages']").click
    placer.click
    find("a[aria-label='Personnages']").click
    placer.click
    assert_selector "[data-room-board-target=hint][hidden]", visible: :all

    # One creature, one sheet (docs/fiches-creatures.md): put, it is let go, and stands once on the map. Placer let it
    # go with its panel still open
    placer.click
    click_board_at_cell(1, 1, shift: true)
    assert_selector game_master_token, visible: :all, count: 1
    assert_selector "[data-room-board-target=hint][hidden]", visible: :all
    assert_selector "button[aria-label='Placer Gobelin sur la carte'][aria-disabled=true]", visible: :all
  end

  test "the menu of a creature's token hides it or takes it off, never renames it" do
    goblin = @game_table.characters.find_by(name: "Gobelin")
    @game_table.board_game_map.board_tokens.create!(character: goblin, column: 3, row: 3, hidden: false)
    open_room_as("maitre")

    # A left click leaves the menu closed: it opens on a right click (decision of Anthony, 6 December)
    find(game_master_token, visible: :all).click
    assert_no_selector "[data-room-board-target=tokenMenu]"
    find(game_master_token, visible: :all).right_click
    within("[data-room-board-target=tokenMenu]") do
      assert_button "Cacher aux joueurs"
      assert_button "Retirer du plateau"
      assert_no_button "Renommer"
    end
  end

  test "the game master puts a player character from its window, once; its menu has no rename" do
    aria = @game_table.characters.find_by(name: "Aria")
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    find("button[data-combat-strip-target=portrait][aria-label^=Aria]").click
    within("#character-sheet-dialog[open]") { click_on "Placer sur la carte" }
    # The window closes: the map is free
    assert_no_selector "#character-sheet-dialog[open]"
    click_board_at_cell(5, 5)

    assert_selector game_master_token("[data-name=Aria][data-hidden=false]"), visible: :all
    using_session(:player) { assert_selector "[data-board-token-id][data-name=Aria]", visible: :all }
    # The window loads afresh once opened again (GameTables::CharacterSheetsController)
    find("button[data-combat-strip-target=portrait][aria-label^=Aria]").click
    assert_selector "#character-sheet-dialog[open] button[aria-disabled=true][data-room-board-kind-param=pc]"
    send_keys :escape
    find(game_master_token("[data-name=Aria]"), visible: :all).right_click
    within("[data-room-board-target=tokenMenu]") do
      assert_button "Cacher aux joueurs"
      assert_no_button "Renommer"
    end
  end

  test "hidden by the game master, the token of a player character stays, faded, for its own player, live" do
    aria = @game_table.characters.find_by(name: "Aria")
    @game_table.board_game_map.board_tokens.create!(character: aria, column: 2, row: 2, hidden: false)
    using_session(:player) { open_room_as("joueur") }
    open_room_as("maitre")

    using_session(:player) { assert_selector "[data-board-token-id][data-name=Aria][data-hidden=false]", visible: :all }
    find(game_master_token("[data-name=Aria]"), visible: :all).right_click
    within("[data-room-board-target=tokenMenu]") { click_on "Cacher aux joueurs" }

    using_session(:player) { assert_selector "[data-board-token-id][data-name=Aria][data-hidden=true]", visible: :all }
  end

  test "a token both in the shared tokens and in the player's own, between two messages, is drawn once, as shared" do
    aria = @game_table.characters.find_by(name: "Aria")
    token = @game_table.board_game_map.board_tokens.create!(character: aria, column: 2, row: 2, hidden: false)
    open_room_as("joueur")
    assert_selector "[data-board-token-id='#{token.id}']", visible: :all

    page.execute_script(<<~JS, token.id)
      const own = document.getElementById("game-room-board-own-tokens")
      const hidden = { id: arguments[0], name: "Aria", kind: "pc", column: 2, row: 2, hidden: true }
      const copy = own.cloneNode()
      copy.dataset.tokens = JSON.stringify([hidden])
      own.replaceWith(copy)
    JS

    assert_selector "[data-board-token-id='#{token.id}'][data-hidden=false]", visible: :all, count: 1
    assert_no_selector "[data-board-token-id='#{token.id}'][data-hidden=true]", visible: :all
  end

  test "a player who moves leaves the menu of the game master open, and the other tokens as they were drawn" do
    aria = @game_table.characters.find_by!(name: "Aria")
    board_map = @game_table.board_game_map
    aria_token = board_map.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    board_map.board_tokens.create!(character: @game_table.characters.find_by!(name: "Gobelin"), column: 5, row: 5)
    open_room_as("maitre")
    goblin = game_master_token("[data-name=Gobelin]")
    find(goblin, visible: :all).right_click
    assert_selector "[data-room-board-target=tokenMenu]", text: "Gobelin"
    page.execute_script("document.querySelector(arguments[0]).dataset.drawnBefore = ''", goblin)

    aria_token.update!(column: 2)
    sender = BoardTokensSender.new(@game_table)
    sender.call([aria])
    sender.send_game_master_tokens

    assert_selector game_master_token("[data-drawn-as^='[2,1,']"), visible: :all
    assert_selector "[data-room-board-target=tokenMenu]", text: "Gobelin"
    assert_selector "#{goblin}[data-drawn-before]", visible: :all
  end

  test "a page whose connection came back draws the tokens it missed, on the same board" do
    open_room_as("joueur")
    execute_script("document.querySelector('#game-room-board-player svg').dataset.sameBoard = ''")
    goblin = @game_table.characters.find_by!(name: "Gobelin")
    drop_what_the_streams_receive
    @game_table.board_game_map.board_tokens.create!(character: goblin, column: 4, row: 4, hidden: false)
    BoardTokensSender.new(@game_table).call([goblin])
    wait_until_dropped
    assert_no_selector "[data-board-token-id][data-name=Gobelin]", visible: :all

    connect_the_streams_again

    assert_selector "[data-board-token-id][data-name=Gobelin]", visible: :all
    assert_selector "#game-room-board-player svg[data-same-board]", visible: :all
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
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

  def game_master_token(state = "")
    "#game-room-board-game-master [data-board-token-id]#{state}"
  end

  def click_board_at_cell(column, row, shift: false)
    board = find("#game-room-board-game-master svg[data-room-board-target=map]")
    page.execute_script(<<~JS, board.native, column, row, shift)
      const [board, column, row, shiftKey] = arguments
      const point = new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24).matrixTransform(board.getScreenCTM())
      const position = { bubbles: true, clientX: point.x, clientY: point.y, shiftKey }
      board.dispatchEvent(new PointerEvent("pointerdown", position))
      board.dispatchEvent(new MouseEvent("click", position))
    JS
  end
end
