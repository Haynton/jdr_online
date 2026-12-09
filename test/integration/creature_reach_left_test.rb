require "test_helper"

# A player's character that leaves the reach of a creature on its turn lets the game master strike it (decision of
# Anthony, 9 December: the same rule as for the players): the gold card of the game master shows only then, the window
# « Attaquer » of the creature opens with the character aimed, measured from the cell it left
# (ReactionOffers::CreatureReachLeft); « Ignorer » lets it go
class CreatureReachLeftTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => [ATTACKS.first.merge("reach" => 1.5)]))
    start_the_turns
  end

  test "the card of the game master shows only once Grom walks out of the goblin's reach" do
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::MAKE_REACT_ID} dialog", count: 0
    sign_out @game_master

    walk_grom_to(1, 5)

    line = @game_table.chat_messages.find_by!(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    assert_equal [1, 3, @goblin.id], line.event_params.values_at("left_column", "left_row", "creature_token_id")
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::MAKE_REACT_ID} dialog" do
      assert_select "h2", text: "Grom quitte l'allonge"
      assert_select "button[data-act-window-creature-param=?]", @goblin.id.to_s, text: "Attaquer"
      assert_select "form[action=?] button", game_table_creature_reactions_path(@game_table), text: "Ignorer"
    end
  end

  test "« Ignorer » lets the goblin's attack go; the card leaves" do
    walk_grom_to(1, 5)
    sign_in @game_master

    delete game_table_creature_reactions_path(@game_table), as: :turbo_stream

    assert_response :success
    line = @game_table.chat_messages.find_by!(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    assert_equal ReactionOffers::IGNORED, line.event_params["reaction"]
    assert_select "turbo-stream[target=?] template dialog", ReactionPromptsHelper::MAKE_REACT_ID, count: 0
  end

  test "only the game master lets it go" do
    walk_grom_to(1, 5)
    sign_in @player

    delete game_table_creature_reactions_path(@game_table), as: :turbo_stream

    assert_response :not_found
    line = @game_table.chat_messages.find_by!(event_key: ReactionOffers::CreatureReachLeft::EVENT_KEY)
    assert_equal ReactionOffers::AWAITED, line.event_params["reaction"]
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

    # Its damage strikes where the hit did, Grom now out of reach
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { part: "damage", attack: 0, target: @grom_token.id }, as: :turbo_stream
    assert_response :ok
  end

  test "the table reads the attack of opportunity without its dice, named so once" do
    give_grom_hit_points
    walk_grom_to(1, 5)
    sign_in @game_master
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { part: "hit", attack: 0, target: @grom_token.id }, as: :turbo_stream
    hit = @game_table.chat_messages.exists?(event_key: "creature_attack_hit")
    if hit
      post game_table_board_token_attack_roll_path(@game_table, @goblin),
           params: { part: "damage", attack: 0, target: @grom_token.id }, as: :turbo_stream
    end

    told = @game_table.chat_messages.where(event_key: TurnAttacks::CreatureAttackTold::TOLD_BY.values.flatten)
    assert_equal 1, told.count
    assert_not told.first.game_master_only
    assert_not told.first.event_params.key?("notation")
    expected = hit ? TurnAttacks::CreatureAttackTold::OPPORTUNITY_STRUCK : TurnAttacks::CreatureAttackTold::OPPORTUNITY_MISSED
    assert_equal expected, told.first.event_key

    sign_in @player
    get game_table_path(@game_table)
    assert_select "#chat_message_#{told.first.id}", text: /fait une attaque d'opportunité contre Grom avec Cimeterre : (touché|raté)/
    assert_select "#chat_message_#{told.first.id}", text: /1d20|contre \d+,/, count: 0
    return unless hit

    # Undone from the feed, the damage takes the line of the table with it
    sign_in @game_master
    damage = @game_table.chat_messages.where(event_key: "creature_damage_dealt").order(:id).first
    post game_table_chat_message_undoing_path(@game_table, damage), as: :turbo_stream
    assert_response :ok
    assert told.first.reload.undone?
  end

  test "opened by the gold card, the window offers its melee attacks alone; a ranged one is refused" do
    bow = { "name" => "Arc court", "to_hit" => 4, "damage" => "1d6+2 perforants", "range" => "24/96" }
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => [bow, *@goblin.character.sheet["attacks"]]))
    walk_grom_to(1, 5)
    sign_in @game_master

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin, opportunity: 1)
    assert_select "input[name=attack]", count: 1
    assert_select "input[name=attack][value='1'][checked]"
    assert_select "input[type=hidden][name=opportunity][value='1']"

    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { part: "hit", attack: 0, target: @grom_token.id, opportunity: 1 }, as: :turbo_stream
    assert_response :unprocessable_content

    get new_game_table_board_token_attack_roll_path(@game_table, @goblin)
    assert_select "input[name=attack]", count: 2
  end

  test "Grom's turn waits for the game master: no move, no attack, no end of turn until « Ignorer »" do
    walk_grom_to(1, 5)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @grom_token), params: { column: 1, row: 6 }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_match "Le MJ décide d&#39;une réaction", response.body
    assert_equal 5, @grom_token.reload.row
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content
    post game_table_turn_end_path(@game_table), params: { from: @grom_token.id }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal @grom_token.id, @game_table.turn_by_turn.reload.current_board_token_id

    sign_in @game_master
    delete game_table_creature_reactions_path(@game_table), as: :turbo_stream
    sign_in @player
    patch game_table_board_token_move_path(@game_table, @grom_token), params: { column: 1, row: 6 }, as: :turbo_stream
    assert_response :ok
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
