require "test_helper"

# What the players answer from afar (decision of Anthony, 9 December: the game master triggers them): a creature
# casting a spell, told by « Lance un sort » on its card, offers Contresort to the characters within its range; a map
# event set as a fall offers Feuille morte (ReactionOffers::InRange)
class ReactionsInRangeTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include ReactionBoard

  PIT = { "key" => "pit", "label" => "Fosse", "description" => "Chute de 3 mètres.", "fall" => true }.freeze

  setup do
    build_the_table
    declare_the_reaction
    start_the_turns
  end

  test "« Lance un sort » of the goblin offers Contresort to Grom, within its range; never Bouclier" do
    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    sign_in @game_master
    get game_table_board_token_action_window_path(@game_table, @goblin)
    assert_select "button", text: "Lance un sort"

    post game_table_board_token_spell_announcement_path(@game_table, @goblin), as: :turbo_stream

    assert_response :ok
    line = @game_table.chat_messages.find_by!(event_key: "creature_spell_announced")
    assert_equal [ReactionOffers::AWAITED, @grom_token.id], line.event_params.values_at("reaction", "target_token_id")
    sign_out @game_master
    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::PROMPT_ID} dialog" do
      assert_select "h2", text: "Gobelin lance un sort"
      assert_select "button", text: "Lancer Contresort"
      assert_select "button", text: /Bouclier|Feuille morte/, count: 0
    end
  end

  test "a creature far beyond the range offers nothing: no « Lance un sort » on its card, a refusal if asked" do
    sign_in @game_master
    get game_table_board_token_action_window_path(@game_table, @far_goblin)
    assert_select "button", text: "Lance un sort", count: 0

    post game_table_board_token_spell_announcement_path(@game_table, @far_goblin), as: :turbo_stream

    assert_response :unprocessable_content
    assert_not @game_table.chat_messages.exists?(event_key: "creature_spell_announced")
  end

  test "Grom walking into a pit set as a fall is offered Feuille morte, never « Autre réaction » on his turn" do
    snapshot = @game_table.template_snapshot
    snapshot["character_fields"]["map_events"] = [PIT]
    @game_table.update!(template_snapshot: snapshot)
    declare_the_described_reaction
    game_map = @grom_token.game_map
    game_map.update!(layout: game_map.layout.merge("events" => [{ "key" => "pit", "column" => 1, "row" => 3, "hidden" => true }]))
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @grom_token), params: { column: 1, row: 3 },
                                                                       as: :turbo_stream

    assert_response :ok
    line = @game_table.chat_messages.find_by!(event_key: "fall_announced")
    assert_equal [@grom_token.id, @grom_token.id], line.event_params.values_at("creature_token_id", "target_token_id")
    get game_table_path(@game_table)
    assert_select "##{ReactionPromptsHelper::PROMPT_ID} dialog" do
      assert_select "h2", text: "Grom tombe"
      assert_select "button", text: "Lancer Feuille morte"
      assert_select "details", count: 0, message: "never « Autre réaction » on its own turn, refused by the server"
    end
  end
end
