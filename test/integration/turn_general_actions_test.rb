require "test_helper"

# A general action of a player on their turn (decisions of 4 December): the window « Actions » lists the general
# actions of the template and the improvised one; each spends its action of the turn and writes its line in the feed,
# « Foncer » adds the speed to the moves of the turn (GeneralActions::Take, GameTables::BoardTokens::
# GeneralActionsController)
class TurnGeneralActionsTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard

  GENERAL_ACTIONS = [
    { "key" => "dash", "label" => "Foncer", "help" => "Votre vitesse une fois de plus.", "turn_action" => "action",
      "effect" => "dash" },
    { "key" => "dodge", "label" => "Esquiver", "turn_action" => "action" },
    { "key" => "disengage", "label" => "Se désengager", "turn_action" => "bonus_action" }
  ].freeze

  setup do
    build_the_table
    declare_the_general_actions
    start_the_turns
    sign_in @player
  end

  test "the window lists the general actions, one line each, their help and what each spends in the tooltip" do
    get new_game_table_board_token_general_action_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "p[role=status]", text: "Choisissez une action."
    assert_select "label[title^='Votre vitesse une fois de plus'][title$=' · Action']", text: /Foncer/
    assert_select "label[title='Action bonus']", text: /Se désengager/
    assert_select "#general-action-improvised"
    assert_select "textarea[name=text][disabled].hidden"
  end

  test "« Foncer » spends the action and adds the speed to the moves of the turn, until the next turn" do
    assert_equal 6, @grom_token.allowance_cells

    take("dash")

    assert_response :ok
    assert_equal 12, @grom_token.reload.allowance_cells
    assert_equal ["action"], @grom_token.turn_actions_spent
    assert_equal %w[general_action_taken Foncer], last_line_of_the_feed
    assert_includes response.body, "turn-movement-#{@grom_token.id}"

    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    @game_table.turn_by_turn.update!(current_board_token: @grom_token)
    assert_equal 6, @grom_token.reload.allowance_cells, "its next turn starts without the dash"
  end

  test "an action already spent is refused; another kind of action of the turn still goes" do
    take("dodge")
    take("dash")
    assert_response :unprocessable_content
    assert_equal 6, @grom_token.reload.allowance_cells

    take("disengage")
    assert_response :ok
    assert_equal %w[action bonus_action], @grom_token.reload.turn_actions_spent
  end

  test "the improvised action needs its words, written in the feed" do
    take("improvised", text: "  ")
    assert_response :unprocessable_content

    take("improvised", text: "Grimper sur la table")
    assert_response :ok
    line = @game_table.chat_messages.last
    assert_equal ["improvised_action_taken", "Grimper sur la table"], [line.event_key, line.event_params["text"]]
  end

  test "out of its turn, an unknown action, or the game master: nothing" do
    take("fly")
    assert_response :unprocessable_content

    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    take("dodge")
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent

    sign_in @game_master
    get new_game_table_board_token_general_action_path(@game_table, @grom_token)
    assert_response :not_found
  end

  private

  # Two actions of a turn, Grom walks 9 m (6 cells of 1.5 m)
  def declare_the_general_actions
    character_fields = CHARACTER_FIELDS.merge(
      "fields" => CHARACTER_FIELDS["fields"] + [{ "key" => "speed", "label" => "Vitesse", "type" => "number" }],
      "grid" => CHARACTER_FIELDS["grid"].merge("speed_from" => "speed"),
      "turn_actions" => [{ "key" => "action", "label" => "Action" },
                         { "key" => "bonus_action", "label" => "Action bonus" }],
      "general_actions" => GENERAL_ACTIONS, "improvised_action" => { "turn_action" => "action" }
    )
    @game_table.update!(template_snapshot: @game_table.template_snapshot.merge("character_fields" => character_fields))
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("speed" => 9))
  end

  def take(choice, text: nil)
    post game_table_board_token_general_action_path(@game_table, @grom_token), params: { choice:, text: },
                                                                               as: :turbo_stream
  end

  def last_line_of_the_feed
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params["action"]]
  end
end
