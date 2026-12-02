require "application_system_test_case"

class TurnByTurnPreparationLiveTest < ApplicationSystemTestCase
  setup do
    create_user("maitre")
    player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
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

    assert_selector "[data-combat-strip-target=round]", text: "Préparation"
    assert_selector "li[data-side=enemy]", visible: :hidden
    assert_no_selector "li[data-side=enemy]"
    assert_empty page.driver.browser.logs.get(:browser).select { |entry| entry.level == "SEVERE" }.map(&:message)
  end

  test "during the preparation, the game master sees the creatures and his buttons" do
    open_room_as("maitre")

    assert_selector "li[data-side=enemy]"
    assert_selector "[data-combat-strip-target=preparationButtons] button", text: "Prêt"
    assert_no_selector "[data-combat-strip-target=startButton]"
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
    assert_no_selector "dialog[aria-labelledby=initiative-prompt-title]", visible: :all
  end

  test "a page whose connection came back asks for the turn by turn again: the strip follows what it missed" do
    open_room_as("maitre")
    TurnByTurns::Ready.new(@game_table.reload).call
    assert_selector "[data-combat-strip-state-value=preparing]"

    execute_script(<<~JS)
      const streams = document.querySelectorAll("turbo-cable-stream-source")
      streams.forEach((stream) => stream.removeAttribute("connected"))
      setTimeout(() => streams.forEach((stream) => stream.setAttribute("connected", "")), 50)
    JS

    assert_selector "[data-combat-strip-state-value=running]"
    assert_selector "[data-combat-strip-target=fightButtons] button", text: "Tour suivant"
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

  private

  def await_the_players_roll
    @game_table.turn_by_turn.destroy!
    template = @game_table.sheet_template
    template.update!(character_fields: template.character_fields.merge(
      "dice_rolls" => { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    ))
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
  end

  def open_room_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    # The browser is the one of the earlier tests: its console is emptied, only the errors of this room count
    page.driver.browser.logs.get(:browser)
    visit game_table_path(@game_table)
    assert_selector "[data-combat-strip-state-value=preparing]"
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
