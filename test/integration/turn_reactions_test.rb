require "test_helper"

# « Réaction » on the card of a player while another fighter plays (decision of Anthony, 5 December: « sorts +
# attaque »): an attack of opportunity with a melee weapon against a creature within reach, or a spell cast out of the
# turn, or a reaction described in the player's words, each spending the reaction (GameTables::BoardTokens::
# ReactionsController, OpportunityAttacksController, ReactionCastsController, DescribedReactionsController)
class TurnReactionsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    declare_the_attack_of_opportunity
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    @grom = @grom_token.character
  end

  test "while another fighter plays, the card offers « Réaction »; never on its own turn" do
    sign_in @player

    get game_table_path(@game_table)
    reaction_path = new_game_table_board_token_reaction_path(@game_table, @grom_token)
    assert_select "#game-room-player-turn-card a[href='#{reaction_path}']", text: "Réagir"
    assert_select "#game-room-player-turn-card [data-spec='turn-card.reserves']", text: "Réaction disponible"

    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    get game_table_path(@game_table)
    assert_select "a[href='#{reaction_path}']", count: 0
  end

  test "the window: one list, the attack of opportunity with each melee weapon, then the spells cast out of the turn" do
    sign_in @player

    get new_game_table_board_token_reaction_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "[role=status]", text: "Cliquez sur le plateau une créature allumée."
    assert_select "label", text: /Attaque d'opportunité\s+Hache · 1,5 m/m
    assert_select "label", text: /Arc court/, count: 0
    assert_select "[data-line='0'] label", text: /Gobelin\s.*1,5 m/m
    assert_select "#turn-reaction-0-target-#{@far_goblin.id}", count: 0, message: "only the creatures within reach"
    assert_select "input[type=radio][name=bonus_die][value='-1d4']"
    assert_select "input[name=situational_bonus]"
    assert_select "button[formaction*='reaction_cast'][formaction*='spell=']", text: /Lancer Bouclier/
    assert_select "button", text: /Lancer Projectile magique/, count: 0
    assert_select "button[type=submit][disabled]", text: "Réagir"
    assert_select "button", text: "Annuler", count: 0
  end

  test "an attack of opportunity hits with the reaction; a second one, a bow or a creature far away is refused" do
    sign_in @player
    path = game_table_board_token_opportunity_attack_path(@game_table, @grom_token)

    post path, params: { line: 1, target: @goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content
    post path, params: { line: 0, target: @far_goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content

    game_master_streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post path, params: { line: 0, target: @goblin.id, bonus_die: "+1d4", situational_bonus: "2" }, as: :turbo_stream
    end
    assert_response :ok
    assert_equal ["reaction"], @grom_token.reload.turn_actions_spent
    line = @game_table.chat_messages.last
    assert_equal ["reaction", 2, "+1d4"], [*line.event_params.values_at("turn_action", "situational_bonus"),
                                           line.event_params.dig("bonus_die", "notation")]
    assert_select "turbo-stream[target=turn-reaction-#{@grom_token.id}] template button[disabled]"
    assert_select "turbo-stream[target=#{CreatureAttacksHelper::ROLL_WINDOW_ID}]", text: /Hache.*contre Gobelin/m
    assert(game_master_streams.any? { |stream| stream["target"] == CreatureAttacksHelper::ROLL_WINDOW_ID })

    post path, params: { line: 0, target: @goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content
  end

  test "never on its own turn, nor without the action the template names for it" do
    sign_in @player
    path = game_table_board_token_opportunity_attack_path(@game_table, @grom_token)

    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    post path, params: { line: 0, target: @goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content

    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    declare_the_attack_of_opportunity(nil)
    post path, params: { line: 0, target: @goblin.id }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "« Lancer Bouclier » out of the turn spends the reaction and the lowest slot, and writes its line" do
    sign_in @player
    path = game_table_board_token_reaction_cast_path(@game_table, @grom_token)

    post path, params: { spell: "magic-missile", slot: "1" }, as: :turbo_stream
    assert_response :unprocessable_content

    post path, params: { spell: "shield", slot: "1" }, as: :turbo_stream
    assert_response :ok
    assert_equal ["reaction"], @grom_token.reload.turn_actions_spent
    assert_equal({ "1" => 1 }, @grom.reload.spell_slots_used)
    assert_equal "spell_cast_with_slot", @game_table.chat_messages.last.event_key

    post path, params: { spell: "shield", slot: "1" }, as: :turbo_stream
    assert_response :unprocessable_content
  end

  test "« Autre réaction »: who plays, then the reaction to describe, its words asked once chosen" do
    declare_the_described_reaction
    sign_in @player

    get new_game_table_board_token_reaction_path(@game_table, @grom_token)

    assert_select "p.text-muted", text: "Gobelin joue."
    assert_select "label", text: /Autre réaction\s+à décrire/m
    assert_select "input#turn-reaction-described[name=line][value=described]"
    assert_select "input[type=text][name=text][hidden][disabled][placeholder='Ce que fait #{@grom.name}']"
    url = game_table_board_token_described_reaction_path(@game_table, @grom_token)
    assert_select "form[data-described-reaction-url-value='#{url}']"
  end

  test "a described reaction spends the reaction and writes its words in the feed; the game master gives it back" do
    declare_the_described_reaction
    sign_in @player
    path = game_table_board_token_described_reaction_path(@game_table, @grom_token)

    post path, params: { text: "  " }, as: :turbo_stream
    assert_response :unprocessable_content

    post path, params: { text: "Je renverse la table devant le gobelin" }, as: :turbo_stream
    assert_response :ok
    assert_equal ["reaction"], @grom_token.reload.turn_actions_spent
    line = @game_table.chat_messages.last
    assert_equal ["improvised_reaction_taken", "Je renverse la table devant le gobelin"],
                 [line.event_key, line.event_params["text"]]
    assert_select "turbo-stream[target=turn-reaction-#{@grom_token.id}] template button[disabled]"
    post path, params: { text: "Encore" }, as: :turbo_stream
    assert_response :unprocessable_content

    sign_in @game_master
    card_streams = capture_turbo_stream_broadcasts([@game_table, @grom.participation]) do
      post game_table_chat_message_undoing_path(@game_table, line), as: :turbo_stream
    end
    assert_empty @grom_token.reload.turn_actions_spent
    assert(card_streams.any? { |stream| stream["target"] == PlayerTurnCardsHelper::CARD_ID },
           "the card of the player draws « Réaction » again, out of their turn")
  end

  test "no described reaction on its own turn, nor when the template names none" do
    sign_in @player
    path = game_table_board_token_described_reaction_path(@game_table, @grom_token)

    post path, params: { text: "Je pare" }, as: :turbo_stream
    assert_response :unprocessable_content

    declare_the_described_reaction
    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    post path, params: { text: "Je pare" }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent
  end

  test "the game master and the other players get no window" do
    sign_in @game_master

    get new_game_table_board_token_reaction_path(@game_table, @grom_token)

    assert_response :not_found
  end
end
