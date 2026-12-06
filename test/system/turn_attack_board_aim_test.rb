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
    assert_selector "turbo-cable-stream-source[connected]", visible: false, count: 3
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

  private

  # The window covers the top left of the board in the small window of the tests: Grom and the goblin in the bottom
  # right corner, the far goblin still out of reach of the axe
  def move_beside_the_window
    @grom_token.update!(column: 34, row: 29)
    @goblin.update!(column: 35, row: 30)
  end
end
