require "test_helper"

# A creature of the game master that leaves the reach of a player's character during the turns offers its attack of
# opportunity, once the creature has arrived (decision of Anthony, 9 December): a line « reach_left » for the game
# master, the window of the player with a button per melee weapon, the attack measured from the cell it left
# (ReactionOffers::ReachLeft, TurnAttacks::WeaponAttack with reaction_to)
class ReachLeftTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    declare_the_attack_of_opportunity
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
  end

  test "the goblin walking away from Grom offers him an attack of opportunity with his axe, never his bow" do
    move_the_goblin_to(6, 2)

    line = @game_table.chat_messages.find_by!(event_key: "reach_left")
    assert_equal ReactionOffers::AWAITED, line.event_params["reaction"]
    assert line.game_master_only
    assert_equal [2, 2], line.event_params.values_at("left_column", "left_row")

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::PROMPT_ID} dialog" do
      assert_select "h2", text: "Gobelin quitte votre allonge"
      assert_select "button[title=Hache]", text: "Hache"
      assert_select "p", text: "Utilise votre réaction.", count: 1
      assert_select "button", text: /Arc court/, count: 0
      assert_select "button", text: /Lancer Bouclier/, count: 0
    end
  end

  test "the attack answers the line from the cell left, and spends the reaction" do
    move_the_goblin_to(6, 2)
    line = @game_table.chat_messages.find_by!(event_key: "reach_left")
    sign_in @player

    post game_table_chat_message_reaction_path(@game_table, line), params: { attack: 0 }, as: :turbo_stream

    assert_response :ok
    assert_equal ReactionOffers::CAST, line.reload.event_params["reaction"]
    assert_equal ["reaction"], @grom_token.reload.turn_actions_spent
    attack = @game_table.chat_messages.where(event_key: TurnAttacks::WeaponAttack::EVENT_KEYS.values).last
    assert_equal [@goblin.id, "reaction"], attack.event_params.values_at("target_token_id", "turn_action")

    post game_table_chat_message_reaction_path(@game_table, line), params: { attack: 0 }, as: :turbo_stream
    assert_response :not_found
  end

  test "no offer for a move within reach, a hidden creature, a reaction spent, or out of the turns" do
    move_the_goblin_to(2, 1)
    @goblin.update!(column: 2, row: 2, hidden: true)
    move_the_goblin_to(6, 2)
    @goblin.update!(column: 2, row: 2, hidden: false)
    @grom_token.update!(turn_actions_spent: ["reaction"])
    move_the_goblin_to(6, 2)
    @goblin.update!(column: 2, row: 2)
    @grom_token.update!(turn_actions_spent: [])
    @game_table.turn_by_turn.update!(status: :preparing)
    move_the_goblin_to(6, 2)

    assert_not @game_table.chat_messages.exists?(event_key: "reach_left")
  end

  private

  def move_the_goblin_to(column, row)
    sign_in @game_master
    patch game_table_board_token_move_path(@game_table, @goblin), params: { column:, row: }, as: :turbo_stream
    assert_response :ok
    sign_out @game_master
  end
end
