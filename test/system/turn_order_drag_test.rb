require "application_system_test_case"

# The game master drags a place of the strip of the fighters to change the order (preparation without rolls)
class TurnOrderDragTest < ApplicationSystemTestCase
  setup do
    User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: User.find_by(username: "maitre"), role: :game_master)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    3.times { |column| tavern.board_tokens.create!(character: creature_like(wolf), column:, row: 4, hidden: false) }
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: false).call
  end

  test "the game master drags the last fighter before the one in front of it: the new order is saved" do
    fighters = open_the_room

    hold_the_last_fighter_dragged_left(fighters)
    page.driver.browser.action.release.perform

    assert_selector "li[data-token-id]:nth-child(2)[data-token-id='#{fighters.last.id}']"
    page.document.synchronize do
      saved = TurnByTurns::Order.new(@game_table.reload).fighters.to_a
      raise Capybara::ExpectationNotMet, "not saved yet" unless saved == [fighters[0], fighters[2], fighters[1]]
    end
  end

  test "a drag still held when the strip is sent again never saves the order it started from" do
    fighters = open_the_room

    hold_the_last_fighter_dragged_left(fighters)
    server_order = [fighters[1], fighters[0], fighters[2]]
    TurnByTurns::Order.new(@game_table).reorder(server_order.map(&:id))
    TurnByTurns::StripSender.new(@game_table.reload).to_game_master
    assert_selector "li[data-token-id]:first-child[data-token-id='#{server_order.first.id}']"
    page.driver.browser.action.release.perform
    sleep 0.5

    assert_equal server_order, TurnByTurns::Order.new(@game_table.reload).fighters.to_a
  end

  test "with the keyboard, a place moved twice in a row: the strip sent again between keeps its focus" do
    fighters = open_the_room
    last = find("li[data-token-id='#{fighters.last.id}'] [data-combat-strip-target=portrait]")

    last.send_keys(%i[alt left])
    assert_selector "li[data-token-id]:nth-child(2)[data-token-id='#{fighters.last.id}']"
    saved_once = [fighters[0], fighters[2], fighters[1]]
    page.document.synchronize { raise Capybara::ExpectationNotMet unless saved_order == saved_once }
    page.active_element.send_keys(%i[alt left])

    moved_twice = [fighters[2], *fighters.first(2)]
    page.document.synchronize { raise Capybara::ExpectationNotMet unless saved_order == moved_twice }
  end

  test "a control of an open quick sheet keeps the focus when the strip is sent again" do
    fighters = open_the_room
    find("[data-group-key='token-#{fighters.first.id}'][data-combat-strip-target=portrait]").click
    sheet = find("section#combat-sheet-token-#{fighters.first.id}")
    sheet.first("button, a, input", minimum: 1).execute_script("this.focus()")
    assert evaluate_script("document.activeElement?.closest('section[id^=combat-sheet]') !== null"), "in the sheet"

    TurnByTurns::StripSender.new(@game_table.reload).to_game_master

    assert_selector "section#combat-sheet-token-#{fighters.first.id}"
    sleep 0.5
    on_a_portrait = "document.activeElement?.closest('[data-combat-strip-target=portrait]') !== null"
    assert_not evaluate_script(on_a_portrait), "the focus stays out of the portrait"
  end

  # The strip turns around the card (TurnCardsHelper): with four fighters, the third and the fourth on the left of
  # the card, the second on its right; the order saved is read again from the first
  test "while the turns run, a thumbnail dragged within its side of the card: the new order is saved" do
    tavern = @game_table.game_maps.first
    tavern.board_tokens.create!(character: @game_table.characters.first, column: 3, row: 4, hidden: false,
                                turn_position: 3)
    TurnByTurns::Ready.new(@game_table.reload).call
    fighters = open_the_room
    assert_selector "#game-room-combat-strip section[data-token-id='#{fighters.first.id}']"

    hold_the_last_fighter_dragged_left(fighters)
    page.driver.browser.action.release.perform

    moved = [fighters[0], fighters[1], fighters[3], fighters[2]]
    page.document.synchronize { raise Capybara::ExpectationNotMet, "not saved yet" unless saved_order == moved }
  end

  # Four fighters: the third and the fourth on the left of the card, the second on its right
  test "while the turns run, a thumbnail of the right side dropped on the left side: the new order is saved" do
    tavern = @game_table.game_maps.first
    tavern.board_tokens.create!(character: @game_table.characters.first, column: 3, row: 4, hidden: false,
                                turn_position: 3)
    TurnByTurns::Ready.new(@game_table.reload).call
    fighters = open_the_room
    second = find("li[data-token-id='#{fighters[1].id}'] [data-combat-strip-target=portrait]")
    fourth = find("li[data-token-id='#{fighters[3].id}'] [data-combat-strip-target=portrait]")

    page.driver.browser.action.move_to(second.native).click_and_hold.move_by(-20, 0).move_by(-200, 0)
        .move_to(fourth.native, -40, 0).move_to(fourth.native, -20, 0).release.perform

    moved = [fighters[0], fighters[2], fighters[1], fighters[3]]
    page.document.synchronize { raise Capybara::ExpectationNotMet, "not saved yet" unless saved_order == moved }
    assert_selector "ol[data-ends-at-card] li[data-token-id='#{fighters[1].id}']"
  end

  # The far left one goes round to the right side at once, before the server answers (here, it never does)
  test "while the turns run, a thumbnail dropped on the left side pushes the far left one to the right side at once" do
    tavern = @game_table.game_maps.first
    tavern.board_tokens.create!(character: @game_table.characters.first, column: 3, row: 4, hidden: false,
                                turn_position: 3)
    TurnByTurns::Ready.new(@game_table.reload).call
    fighters = open_the_room
    assert_selector "ol[data-ends-at-card] li[data-token-id='#{fighters[2].id}']"
    page.execute_script("window.fetch = () => new Promise(() => {})")
    second = find("li[data-token-id='#{fighters[1].id}'] [data-combat-strip-target=portrait]")
    fourth = find("li[data-token-id='#{fighters[3].id}'] [data-combat-strip-target=portrait]")

    page.driver.browser.action.move_to(second.native).click_and_hold.move_by(-20, 0).move_by(-200, 0)
        .move_to(fourth.native, -40, 0).move_to(fourth.native, -20, 0).release.perform

    assert_selector "ol[data-drop-list]:not([data-ends-at-card]) li[data-token-id='#{fighters[2].id}']"
    assert_selector "ol[data-ends-at-card] li[data-token-id]", count: 2
  end

  test "in the window of the fighters, a picture dragged saves the whole order, the window stays; a click opens a sheet" do
    TurnByTurns::Ready.new(@game_table.reload).call
    fighters = open_the_room
    # « +N » shows only on a narrow screen: clicked here through the page
    first("button[aria-controls=game-room-fighters-window]", visible: :all).execute_script("this.click()")
    assert_selector "dialog#game-room-fighters-window[open]"

    last = find("#game-room-fighters-window li[data-token-id='#{fighters.last.id}'] button")
    page.driver.browser.action.move_to(last.native).click_and_hold
        .move_by(-30, 0).move_by(-30, 0).move_by(-30, 0).move_by(-30, 0).move_by(-30, 0).perform
    page.driver.browser.action.release.perform

    moved = [fighters[0], fighters[2], fighters[1]]
    page.document.synchronize { raise Capybara::ExpectationNotMet, "not saved yet" unless saved_order == moved }
    assert_selector "dialog#game-room-fighters-window[open] li[data-token-id]:nth-child(2)" \
                    "[data-token-id='#{fighters.last.id}']"

    find("#game-room-fighters-window li[data-token-id='#{fighters[1].id}'] button").click
    assert_no_selector "dialog#game-room-fighters-window[open]"
    assert_selector "section#combat-sheet-token-#{fighters[1].id}"
  end

  private

  def open_the_room
    visit new_user_session_path
    fill_in "user_email", with: "maitre@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    wait_for_controller("[data-controller~=combat-strip]", "combat-strip")
    TurnByTurns::Order.new(@game_table.reload).fighters.to_a
  end

  def saved_order
    TurnByTurns::Order.new(@game_table.reload).fighters.to_a
  end

  # Past the middle of the fighter in front of it, without releasing
  def hold_the_last_fighter_dragged_left(fighters)
    last = find("li[data-token-id='#{fighters.last.id}'] [data-combat-strip-target=portrait]")
    page.driver.browser.action.move_to(last.native).click_and_hold
        .move_by(-20, 0).move_by(-25, 0).move_by(-25, 0).perform
  end
end
