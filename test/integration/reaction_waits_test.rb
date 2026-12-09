require "test_helper"
require "turbo/broadcastable/test_helper"

# The game master sees the reaction a player still owes in the window of actions of the creature that hit them, and is told
# when it is let go (decision of Anthony, 4 December: no timer, « Dégâts » stays usable; ReactionOffers::Screens,
# game_rooms/_reaction_wait)
class ReactionWaitsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper
  include TurnAttackBoard
  include ReactionBoard

  setup do
    build_the_table
    declare_the_reaction
    start_the_turns
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
  end

  test "« En attente de la réaction de Grom » in the window of the goblin, sent to the game master" do
    game_master = [@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]
    streams = capture_turbo_stream_broadcasts(game_master) { goblin_rolls(16) }

    assert_includes streams.pluck("target"), ReactionPromptsHelper.wait_id(@goblin)
    sign_in @game_master
    get game_table_board_token_action_window_path(@game_table, @goblin)
    assert_select "##{ReactionPromptsHelper.wait_id(@goblin)}:not([hidden])", text: "En attente de la réaction de Grom"
  end

  test "let go: a line for the game master alone, and the wait leaves the window" do
    line = goblin_rolls(16)
    sign_in @player

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      delete game_table_chat_message_reaction_path(@game_table, line), as: :turbo_stream
    end

    ignored = @game_table.chat_messages.last
    assert_equal ["reaction_ignored", "Grom", "Gobelin"],
                 [ignored.event_key, *ignored.event_params.values_at("fighter", "creature")]
    assert ignored.game_master_only?
    assert_includes streams.pluck("target"), ReactionPromptsHelper.wait_id(@goblin)
    sign_in @game_master
    get game_table_board_token_action_window_path(@game_table, @goblin)
    assert_select "##{ReactionPromptsHelper.wait_id(@goblin)}[hidden]"
  end

  test "a spell cast: the wait leaves the quick sheet too" do
    line = goblin_rolls(16)
    sign_in @player

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_chat_message_reaction_path(@game_table, line), params: { spell: "shield", slot: "1" },
                                                                     as: :turbo_stream
    end

    assert_includes streams.pluck("target"), ReactionPromptsHelper.wait_id(@goblin)
    assert_nil ReactionOffers.awaited_line_of_creature(@goblin)
  end
end
