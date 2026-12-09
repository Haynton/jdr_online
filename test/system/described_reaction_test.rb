require "application_system_test_case"

# « Autre réaction » of the window of a reaction opened by a real trigger (game_rooms/_reaction_prompt), in the
# browser: opened, its field asks the words, « Réagir » sends them to the feed and closes the window
class DescribedReactionTest < ApplicationSystemTestCase
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    declare_the_described_reaction
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
  end

  test "a hit opens the window; the words of « Autre réaction » go to the feed, and the window closes" do
    goblin_rolls(16)

    # Sent live, in the language of the template of the test
    within("##{ReactionPromptsHelper::PROMPT_ID} dialog[open]") do
      assert_selector "button", text: /Bouclier/
      find("details summary").click
      fill_in "text", with: "Je pousse le gobelin dans la fontaine"
      find("details button[type=submit]").click
    end

    assert_selector "#game-room-chat-feed", text: /Grom.*Je pousse le gobelin dans la fontaine/
    assert_no_selector "##{ReactionPromptsHelper::PROMPT_ID} dialog"
  end
end
