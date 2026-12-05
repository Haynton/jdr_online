require "test_helper"
require "turbo/broadcastable/test_helper"

# The hit points of an NPC or an enemy on the board (GameTables::BoardTokens::HitPointsController, TokenHitPoints):
# saved by the game master alone, on its token for a copy, on its character for one of a kind, sent to the game master
class TokenHitPointsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  NPC_FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" }
  ] }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: NPC_FIELDS)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "hp" => hit_points(7) })
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, @tavern).call
    @first_goblin = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    @second_goblin = @tavern.board_tokens.create!(character: @goblin, column: 2, row: 1)
  end

  test "the game master hurts one goblin, the other keeps its hit points, the game master alone is told" do
    sign_in @game_master

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -3 }
      end
      targets = game_master_broadcasts.map { |stream| stream["target"] }
      assert_equal ["token-#{@first_goblin.id}-hit-points", "token-#{@first_goblin.id}-hit-points-bar",
                    "combat-ring-token-#{@first_goblin.id}", "combat-bar-token-#{@first_goblin.id}"], targets
    end

    assert_response :ok
    assert_empty players_broadcasts
    assert_equal hit_points(7, current: 4), @first_goblin.reload.hit_points
    assert_equal hit_points(7), @second_goblin.reload.hit_points
    assert_select "turbo-stream[action=replace][target=token-#{@first_goblin.id}-hit-points]", text: %r{4/7}
    assert_select "turbo-stream[action=replace][target=combat-ring-token-#{@first_goblin.id}]"
  end

  test "the hit points stay between 0 and their maximum" do
    sign_in @game_master

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -20 }
    assert_equal 0, @first_goblin.reload.hit_points["current"]

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: 30 }
    assert_equal 7, @first_goblin.reload.hit_points["current"]
  end

  test "a character one of a kind keeps its hit points in its own sheet" do
    innkeeper = @game_table.characters.create!(kind: :npc, name: "Aubergiste", one_of_a_kind: true,
                                               sheet: { "hp" => hit_points(5) })
    token = @tavern.board_tokens.create!(character: innkeeper, column: 3, row: 1)
    sign_in @game_master

    patch game_table_board_token_hit_points_path(@game_table, token), params: { delta: -2 }

    assert_equal 3, innkeeper.reload.sheet["hp"]["current"]
    assert_equal 3, token.reload.hit_points["current"]
  end

  test "a player cannot change the hit points of a creature" do
    sign_in @player

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -3 }

    assert_response :not_found
    assert_equal 7, @first_goblin.reload.hit_points["current"]
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def hit_points(max, current: max)
    { "current" => current, "max" => max }
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
