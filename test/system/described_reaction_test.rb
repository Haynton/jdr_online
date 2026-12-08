require "application_system_test_case"

# « Autre réaction » of the window « Réaction », in the browser (described_reaction_controller.js): chosen, its field
# shows, the d20 of the attack leaves and « Réagir » sends the words; back on the attack, the window is as before
class DescribedReactionTest < ApplicationSystemTestCase
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    declare_the_attack_of_opportunity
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

  test "the words of the reaction go to the feed, and « Réaction » greys on the card" do
    find("a[data-turbo-frame=#{TurnReactionsHelper::FRAME}]").click
    assert_selector "dialog[open] [data-controller~=described-reaction]"
    wait_for_controller("dialog[open] form", "described-reaction")

    find("label", text: "Autre réaction").click
    assert_text "Décrivez ce que fait Grom, puis validez."
    assert_selector "dialog[open] button[type=submit][disabled]", text: "Réagir"
    assert_no_selector "dialog[open] [data-described-reaction-target=attackPart]"

    find("label", text: "Attaque d'opportunité").click
    assert_no_selector "dialog[open] input[name=text]"
    assert_selector "dialog[open] [data-described-reaction-target=attackPart]", count: 3
    find("label", text: "Autre réaction").click
    fill_in "text", with: "Je pousse le gobelin dans la fontaine"

    find("dialog[open] button[type=submit]", text: "Réagir").click

    assert_selector "#game-room-chat-feed", text: "Grom réagit : « Je pousse le gobelin dans la fontaine »"
    assert_selector "#game-room-player-turn-card button[disabled]", text: "Réagir"
  end
end
