require "application_system_test_case"

# The window « Attaquer » and the board, in the browser (turn_attack_form_controller.js, room_board_controller.js#aim,
# map_editor/aim_marks.js): the window opens above the card, the page still usable; the creatures the weapon chosen
# reaches are lit on the board, and one clicked there is chosen in the window, aimed at from the attacker
class TurnAttackBoardAimTest < ApplicationSystemTestCase
  include TurnAttackBoard

  setup do
    build_the_table
    move_beside_the_window
    start_the_turns
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("[data-controller~=room-board]", "room-board")
  end

  test "the creatures within reach are lit, and one clicked on the board is chosen in the window" do
    find("a[data-turbo-frame=#{TurnAttacksHelper::FRAME}]").click
    assert_selector "dialog[open] [data-controller~=turn-attack-form]"

    within("[data-aim-marks]") { assert_selector "circle", count: 1 }
    find("[data-board-token-id='#{@goblin.id}']").click

    assert_selector "dialog[open] input[name=target][value='#{@goblin.id}']:checked", visible: :all
    within("[data-aim-marks]") { assert_selector "line", count: 1 }

    find("dialog[open] header [data-action='frame-dialog#close']").click
    assert_no_selector "[data-aim-marks]"
  end

  test "the window of the turn closes once the turn is over, sent by the server" do
    find("a[data-turbo-frame=#{TurnAttacksHelper::FRAME}]").click
    assert_selector "dialog[open] [data-controller~=turn-attack-form]"

    TurnByTurns::NextTurn.new(@game_table).call
    TurnByTurns::StripSender.new(@game_table).to_players_on_a_new_turn(previous: @grom_token, rolled_characters: [])

    assert_selector "##{PlayerTurnCardsHelper::CARD_ID}[data-player-turn-card=waiting]"
    assert_no_selector "dialog[open] [data-controller~=turn-attack-form]"
  end

  test "a creature that walks away while the window is open: the window works its reach out again" do
    find("a[data-turbo-frame=#{TurnAttacksHelper::FRAME}]").click
    assert_selector "dialog[open] [data-line='0'] input[name=target][value='#{@goblin.id}']", visible: :all

    @goblin.update!(column: 9, row: 9)
    BoardTokensSender.new(@game_table).call

    assert_selector "dialog[open] label", text: /Hache\s*Hors de portée/m
    assert_no_selector "dialog[open] [data-line='0'] input[name=target][value='#{@goblin.id}']", visible: :all
  end

  test "while the game master decides on a reaction, Grom dropped elsewhere goes back, and a bubble says why" do
    ChatMessage.record_event(@game_table, ReactionOffers::CreatureReachLeft::EVENT_KEY, game_master_only: true,
                                          creature: "Gobelin", creature_token_id: @goblin.id, target: "Grom",
                                          target_token_id: @grom_token.id, reaction: ReactionOffers::AWAITED,
                                          round: @game_table.turn_by_turn.round)

    start = screen_point(34, 29)
    page.driver.browser.action.move_to_location(*start).click_and_hold
        .move_to_location(start.first + 10, start.last).move_to_location(*screen_point(33, 29)).release.perform

    assert_selector "[role=alert]", text: "Le MJ décide d'une réaction"
    assert_equal 34, @grom_token.reload.column
  end

  test "the attack rolls in its window, the bonus of « Attaquer » under it, its damage after a hit, then it goes away" do
    find("a[data-turbo-frame=#{TurnAttacksHelper::FRAME}]").click
    assert_selector "dialog[open] [data-controller~=turn-attack-form]"
    find("[data-board-token-id='#{@goblin.id}']").click
    find("dialog[open] [data-action='unfold#toggle']").click
    find("dialog[open] [data-action='number-stepper#increase']").click
    assert_field "situational_bonus", with: "1"
    find("label", text: "+1d4").click
    page.save_screenshot(ENV["SHOT_FORM"]) if ENV["SHOT_FORM"]
    find("dialog[open] [data-turn-attack-form-target=submit]").click

    within("##{CreatureAttacksHelper::ROLL_WINDOW_ID}") do
      assert_selector "[data-settled]", wait: 10
      assert_text(/Touché !|Coup critique !|Raté\./)
      assert_text "+3 à l'attaque, +1 de bonus"
      assert_text(/\+1d4 : [1-4]/)
      assert_no_text "contre une CA"
    end
    page.save_screenshot(ENV["SHOT_WINDOW"]) if ENV["SHOT_WINDOW"]
    roll_the_damage_after_a_hit
    assert_no_selector "##{CreatureAttacksHelper::ROLL_WINDOW_ID} [data-controller=creature-attack-roll]", wait: 10
  end

  private

  # A hit waits for « Lancer les dégâts », without a cross; a miss has nothing more to roll
  def roll_the_damage_after_a_hit
    within("##{CreatureAttacksHelper::ROLL_WINDOW_ID}") do
      return if has_text?("Raté.", wait: 0)

      assert_no_selector "[data-action~='creature-attack-roll#close']"
      click_on "Lancer les dégâts"
      assert_text(/dégâts tranchants/, wait: 10)
    end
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

  # The window covers the top left of the board in the small window of the tests: Grom and the goblin in the bottom
  # right corner, the far goblin still out of reach of the axe
  def move_beside_the_window
    @grom_token.update!(column: 34, row: 29)
    @goblin.update!(column: 35, row: 30)
  end
end
