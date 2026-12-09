require "test_helper"
require "turbo/broadcastable/test_helper"

# A creature that hits a player's character offers them their reaction, out of its turn (decisions of Anthony,
# 4 December): a window with the spells whose casting time is spent out of the turn (« Bouclier »), cast with the
# reaction and the lowest slot left, or let go (ReactionOffers, GameTables::ChatMessages::ReactionsController)
class ReactionOffersTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    @grom = @grom_token.character
  end

  test "a hit offers the reaction to the player, in a window of their own room" do
    streams = capture_turbo_stream_broadcasts([@game_table, @grom.participation]) { @line = goblin_rolls(16) }

    assert_equal ReactionOffers::AWAITED, @line.reload.event_params["reaction"]
    assert_equal([%w[replace game-room-reaction]], streams.map { |stream| [stream["action"], stream["target"]] })
    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::PROMPT_ID} dialog" do
      assert_select "h2", text: "Gobelin vous touche"
      assert_select "p", text: "Cimeterre : 20 contre votre CA de 12."
      assert_select "button", text: "Lancer Bouclier"
      assert_select "p", text: "Utilise votre réaction et un emplacement de niveau 1."
      assert_select "button", text: "Projectile magique", count: 0
      # Représailles infernales answers a damage, not a hit
      assert_select "button", text: /Représailles infernales/, count: 0
    end
  end

  test "a damage taken offers the spells that answer it, and only them" do
    give_grom_hit_points
    line = goblin_wounds(3)

    assert_equal ReactionOffers::AWAITED, line.event_params["reaction"]
    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::PROMPT_ID} dialog" do
      assert_select "h2", text: "Gobelin vous blesse"
      assert_select "p", text: "Cimeterre : 5 dégâts."
      assert_select "button", text: "Lancer Représailles infernales"
      assert_select "button", text: "Lancer Bouclier", count: 0
    end

    post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "hellish-rebuke", slot: "1" },
                                                                   as: :turbo_stream
    assert_response :ok
    assert_equal ReactionOffers::CAST, line.reload.event_params["reaction"]
  end

  test "a spell that does not answer the hit is refused, the line still waits" do
    line = goblin_rolls(16)
    sign_in @player

    post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "hellish-rebuke", slot: "1" },
                                                                   as: :turbo_stream

    assert_empty @grom_token.reload.turn_actions_spent
    assert_equal ReactionOffers::AWAITED, line.reload.event_params["reaction"]
  end

  test "nothing is offered for a miss, a reaction spent, no spell to cast, or out of the turns" do
    assert_nil goblin_rolls(7).event_params["reaction"]

    @grom_token.update!(turn_actions_spent: ["reaction"])
    assert_nil goblin_rolls(16).event_params["reaction"]

    @grom_token.update!(turn_actions_spent: [], attacks_made: 0)
    @grom.update!(spell_slots_used: { "1" => 4, "2" => 2 })
    assert_nil goblin_rolls(16).event_params["reaction"]

    @grom.update!(spell_slots_used: {})
    @game_table.turn_by_turn.update!(status: :preparing)
    assert_nil goblin_rolls(16).event_params["reaction"]
  end

  test "« Lancer Bouclier » spends the reaction and the lowest slot, writes its line, closes the window" do
    line = goblin_rolls(16)
    sign_in @player

    post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "shield", slot: "1" },
                                                                   as: :turbo_stream

    assert_response :ok
    assert_equal ["reaction"], @grom_token.reload.turn_actions_spent
    assert_equal({ "1" => 1 }, @grom.reload.spell_slots_used)
    assert_equal ReactionOffers::CAST, line.reload.event_params["reaction"]
    cast_line = @game_table.chat_messages.last
    assert_equal ["spell_cast_with_slot", "Bouclier", "reaction"],
                 [cast_line.event_key, *cast_line.event_params.values_at("spell", "turn_action")]
    assert_select "turbo-stream[action=replace][target=#{ReactionPromptsHelper::PROMPT_ID}]"
    assert_not_includes response.body, "reaction-prompt-title"
  end

  test "hit on its own turn: the reaction spent goes to the card of the game master too" do
    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    line = goblin_rolls(16)
    sign_in @player

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "shield", slot: "1" },
                                                                     as: :turbo_stream
    end

    assert_includes streams.pluck("target"), "turn-actions-#{@grom_token.id}"
  end

  test "« Ignorer » lets it go once; a spell of the turn is refused, the hit still waits" do
    line = goblin_rolls(16)
    sign_in @player

    post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "magic-missile", slot: "1" },
                                                                   as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal ReactionOffers::AWAITED, line.reload.event_params["reaction"]

    delete game_table_chat_message_reaction_path(@game_table, line), as: :turbo_stream
    assert_response :ok
    assert_equal ReactionOffers::IGNORED, line.reload.event_params["reaction"]
    assert_empty @grom_token.reload.turn_actions_spent

    delete game_table_chat_message_reaction_path(@game_table, line), as: :turbo_stream
    assert_response :not_found
  end

  test "only the player of the character answers; a new hit lets the older go" do
    older = goblin_rolls(16)
    newer = goblin_rolls(17)
    assert_equal ReactionOffers::IGNORED, older.reload.event_params["reaction"]

    sign_in @game_master
    delete game_table_chat_message_reaction_path(@game_table, newer), as: :turbo_stream
    assert_response :not_found
    assert_equal ReactionOffers::AWAITED, newer.reload.event_params["reaction"]
  end
end
