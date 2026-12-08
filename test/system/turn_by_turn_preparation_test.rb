require "application_system_test_case"

class TurnByTurnPreparationLiveTest < ApplicationSystemTestCase
  include LostLiveMessages

  setup do
    create_user("maitre")
    player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, locale: "fr")
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    tavern.board_tokens.create!(character: wolf, column: 1, row: 4, hidden: false)
    tavern.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
  end

  test "during the preparation, a player's strip shows no creature and no button, without an error" do
    open_room_as("joueur")

    assert_selector "[data-strip-part=status]", text: "Préparation"
    assert_no_selector "li[data-side=enemy]", visible: :all
    assert_empty page.driver.browser.logs.get(:browser).select { |entry| entry.level == "SEVERE" }.map(&:message)
  end

  test "during the preparation, the game master sees the creatures and his buttons" do
    open_room_as("maitre")

    assert_selector "li[data-side=enemy]"
    assert_selector "[data-strip-part=preparation] button", text: "Prêt"
    assert_no_selector "button", text: "Lancer le tour par tour"
  end

  test "the window of the roll of initiative stays open, even after Escape pressed twice" do
    await_the_players_roll
    open_room_as("joueur")
    assert_selector "dialog[open][aria-labelledby=initiative-prompt-title]"

    2.times do
      find("dialog[open][aria-labelledby=initiative-prompt-title]").send_keys(:escape)
      assert_selector "dialog[open][aria-labelledby=initiative-prompt-title]"
    end

    click_on "Lancer le dé (d20)"
    assert_selector "dialog[open][aria-labelledby=initiative-prompt-title] [role=status]"
    click_on "Fermer"
    assert_no_selector "dialog[aria-labelledby=initiative-prompt-title]", visible: :all
  end

  test "a page whose connection came back asks for what it missed: the strip follows" do
    open_room_as("maitre")
    drop_what_the_streams_receive
    start_the_fight_from_another_tab
    wait_until_dropped
    assert_no_selector "[data-combat-strip-state-value=running]"

    connect_the_streams_again

    assert_selector "[data-combat-strip-state-value=running]"
    assert_selector "#game-room-combat-strip button", text: "Tour suivant"
  end

  test "a message lost on the way is asked again when the next one comes" do
    open_room_as("maitre")
    drop_what_the_streams_receive
    start_the_fight_from_another_tab
    wait_until_dropped
    assert_no_selector "[data-combat-strip-state-value=running]"
    stop_dropping

    Turbo::StreamsChannel.broadcast_remove_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, target: "nothing")
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "nothing")

    assert_selector "[data-combat-strip-state-value=running]"
    assert_selector "#game-room-combat-strip button", text: "Tour suivant"
  end

  test "the window of the roll comes back modal after Back, without an error" do
    await_the_players_roll
    open_room_as("joueur")
    assert_selector "dialog[open][aria-labelledby=initiative-prompt-title]"

    execute_script("Turbo.visit('#{game_tables_path}')")
    assert_no_selector "dialog[aria-labelledby=initiative-prompt-title]", visible: :all
    page.driver.browser.logs.get(:browser)
    page.go_back

    modal = "document.querySelector('dialog[aria-labelledby=initiative-prompt-title]')?.matches(':modal')"
    page.document.synchronize { raise Capybara::ExpectationNotMet unless evaluate_script(modal) }
    assert_empty page.driver.browser.logs.get(:browser).select { |entry| entry.level == "SEVERE" }.map(&:message)
  end

  test "the panel of the initiatives of the game master follows a player's roll live, then « Lancer pour eux »" do
    await_the_players_roll
    @game_table.update!(locale: "fr")
    open_room_as("maitre")
    assert_selector "section[data-initiative-tracker] li", text: /Aria\s+En attente/

    aria = @game_table.characters.find_by(name: "Aria").participation
    TurnByTurns::PlayerInitiative.new(aria, random: Random.new(1)).call
    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    initiative = BoardToken.find_by(character: aria.character).initiative
    assert_selector "section[data-initiative-tracker] li", text: /Aria\s+#{initiative}/
    assert_selector "section[data-initiative-tracker] p", text: "Tout le monde a lancé"
    assert_no_selector "section[data-initiative-tracker] button", text: "Lancer pour eux"

    click_on "Prêt"
    assert_selector "[data-combat-strip-state-value=running]", visible: :all
    assert_no_selector "section[data-initiative-tracker]"
  end

  private

  test "during the turns, the game master puts a player without a token from « Hors combat », who is asked to roll" do
    aria = @game_table.characters.find_by!(name: "Aria")
    BoardToken.where(character: aria).destroy_all
    await_the_players_roll
    TurnByTurns::Ready.new(@game_table.reload).call
    visit_room_as("maitre")
    assert_selector "[data-combat-strip-state-value=running]", visible: :all

    find("button[aria-controls=#{OutOfFightHelper::LIST_ID}]").click
    within("##{OutOfFightHelper::LIST_ID}") { click_on "Placer Aria" }
    assert_selector "##{OutOfFightHelper::LIST_ID}", visible: :hidden
    click_board_at_cell(7, 7)

    assert_selector "#game-room-board-game-master [data-board-token-id]", text: "AR"
    token = BoardToken.find_by!(character: aria)
    assert_equal [7, 7], token.values_at(:column, :row)
    assert_equal [token], TurnByTurns::AwaitedInitiative.new(@game_table.reload).tokens, "its player is asked to roll"
  end

  def await_the_players_roll
    @game_table.turn_by_turn.destroy!
    template = @game_table.sheet_template
    template.update!(character_fields: template.character_fields.merge(
      "dice_rolls" => { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    ))
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
  end

  # « Prêt » clicked in another tab of the game master: the strip sent to the table (TurnByTurnsController#update)
  def start_the_fight_from_another_tab
    TurnByTurns::Ready.new(@game_table.reload).call
    TurnByTurns::InitiativePromptsSender.new(@game_table).call
    strips = TurnByTurns::StripSender.new(@game_table)
    strips.to_game_master
    strips.to_players
  end

  def open_room_as(username)
    visit_room_as(username)
    assert_selector "[data-combat-strip-state-value=preparing]"
  end

  def visit_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    # The browser is the one of the earlier tests: its console is emptied, only the errors of this room count
    page.driver.browser.logs.get(:browser)
    visit game_table_path(@game_table)
    # The stream of the table, the one of the game master or of the player, and the personal one
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end

  def click_board_at_cell(column, row)
    board = find("#game-room-board-game-master svg[data-room-board-target=map]")
    page.execute_script(<<~JS, board.native, column, row)
      const [board, column, row] = arguments
      const point = new DOMPoint((column + 0.5) * 24, (row + 0.5) * 24).matrixTransform(board.getScreenCTM())
      const position = { bubbles: true, clientX: point.x, clientY: point.y }
      board.dispatchEvent(new PointerEvent("pointerdown", position))
      board.dispatchEvent(new MouseEvent("click", position))
    JS
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
