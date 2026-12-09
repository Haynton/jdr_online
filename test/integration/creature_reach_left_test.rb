require "test_helper"

# A player's character that leaves the reach of a creature on its turn lets the game master strike it (decision of
# Anthony, 9 December: the same rule as for the players): « Faire réagir » shows only then, the window « Attaquer » of
# the creature opens with the character aimed, measured from the cell it left (ReactionOffers::CreatureReachLeft)
class CreatureReachLeftTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => [ATTACKS.first.merge("reach" => 1.5)]))
    start_the_turns
  end

  test "« Faire réagir » shows only once Grom walks out of the goblin's reach" do
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::MAKE_REACT_ID} button", count: 0
    sign_out @game_master

    walk_grom_to(1, 5)

    line = @game_table.chat_messages.find_by!(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    assert_equal [1, 3, @goblin.id], line.event_params.values_at("left_column", "left_row", "creature_token_id")
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::MAKE_REACT_ID} button[data-act-window-creatures-param=?]",
                  "[#{@goblin.id}]", text: "Faire réagir"
  end

  test "the window « Attaquer » of the goblin aims at Grom where he left; its hit answers the line" do
    walk_grom_to(1, 5)
    line = @game_table.chat_messages.find_by!(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    sign_in @game_master

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "input[type=radio][name=target][value='#{@grom_token.id}'][checked]"
    assert_select "button[type=submit][name=part]:not([disabled])"

    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { part: "hit", attack: 0, target: @grom_token.id }, as: :turbo_stream
    assert_response :ok
    assert_equal ReactionOffers::CAST, line.reload.event_params["reaction"]
    assert_empty ReactionOffers.creature_lines_awaited(@game_table)
  end

  test "no line for a walk within reach; the next turn lets it go" do
    walk_grom_to(1, 2)
    assert_not @game_table.chat_messages.exists?(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)

    walk_grom_to(1, 5)
    assert_equal 1, ReactionOffers.creature_lines_awaited(@game_table).count
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    assert_empty ReactionOffers.creature_lines_awaited(@game_table)
  end

  private

  def walk_grom_to(column, row)
    sign_in @player
    patch game_table_board_token_move_path(@game_table, @grom_token), params: { column:, row: }, as: :turbo_stream
    assert_response :ok
    sign_out @player
  end
end
