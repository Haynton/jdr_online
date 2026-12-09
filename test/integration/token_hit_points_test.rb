require "test_helper"
require "turbo/broadcastable/test_helper"

# The hit points of an NPC or an enemy on the board (GameTables::BoardTokens::HitPointsController, TokenHitPoints):
# saved by the game master alone, on its character, from its token or its window (GameTables::NpcHitPointsController),
# sent to the game master
class TokenHitPointsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  NPC_FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" },
    { "key" => "temp_hp", "label" => "Points de vie temporaires", "type" => "resource", "absorbs_damage_for" => "hp",
      "internal" => true, "section" => "Combat" }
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
    @second_goblin = @tavern.board_tokens.create!(character: creature_like(@goblin), column: 2, row: 1)
  end

  test "the game master hurts one goblin, the other keeps its hit points, the game master alone is told" do
    sign_in @game_master

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -3 }
      end
      targets = game_master_broadcasts.map { |stream| stream["target"] }
      assert_equal vitals_targets("npc-#{@goblin.id}") + vitals_targets("token-#{@first_goblin.id}", token: true),
                   targets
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

  test "its temporary hit points, set by the game master, take a loss first, as the rules say" do
    sign_in @game_master
    path = game_table_board_token_hit_points_path(@game_table, @first_goblin)

    patch path, params: { temporary_hit_points_delta: 5 }
    assert_equal 5, @first_goblin.reload.temporary_hit_points

    patch path, params: { delta: -3 }
    assert_equal [7, 2], [@first_goblin.reload.hit_points["current"], @first_goblin.temporary_hit_points]

    patch path, params: { delta: -4 }
    assert_equal [5, 0], [@first_goblin.reload.hit_points["current"], @first_goblin.temporary_hit_points]
    assert_not @goblin.reload.sheet.key?("temp_hp")

    patch path, params: { delta: 2 }
    assert_equal [7, 0], [@first_goblin.reload.hit_points["current"], @first_goblin.temporary_hit_points]
  end

  test "the hit points live in the sheet of the creature, its token reads them there" do
    sign_in @game_master

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -2 }

    assert_equal 5, @goblin.reload.sheet["hp"]["current"]
    assert_not @first_goblin.reload.has_attribute?(:sheet)
  end

  test "the game master types the damage or the heal at once, from the token or the window; nothing typed changes nothing" do
    sign_in @game_master

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin),
          params: { typed_amount: "5", typed_direction: "damage" }
    assert_equal 2, @first_goblin.reload.hit_points["current"]

    patch game_table_npc_hit_points_path(@game_table, @goblin), params: { typed_amount: "3", typed_direction: "heal" }
    assert_equal 5, @first_goblin.reload.hit_points["current"]

    patch game_table_npc_hit_points_path(@game_table, @goblin), params: { typed_amount: "", typed_direction: "damage" }
    assert_equal 5, @first_goblin.reload.hit_points["current"]
  end

  test "its window changes them on its character, placed on the board or not; its tokens are told too" do
    sign_in @game_master
    bandit = @game_table.characters.create!(kind: :monster, name: "Bandit", sheet: { "hp" => hit_points(9) })

    broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_npc_hit_points_path(@game_table, @goblin), params: { delta: -2 }
    end
    assert_equal(vitals_targets("npc-#{@goblin.id}") + vitals_targets("token-#{@first_goblin.id}", token: true),
                 broadcasts.map { |stream| stream["target"] })
    assert_equal 5, @first_goblin.reload.hit_points["current"]

    patch game_table_npc_hit_points_path(@game_table, bandit), params: { temporary_hit_points_delta: 4 }
    patch game_table_npc_hit_points_path(@game_table, bandit), params: { delta: -6 }
    assert_equal [7, 0], [bandit.reload.hit_points["current"], bandit.temporary_hit_points]
    assert_select "turbo-stream[action=replace][target=npc-#{bandit.id}-hit-points]", text: %r{7/9}
  end

  test "a player cannot change the hit points of a creature" do
    sign_in @player

    patch game_table_board_token_hit_points_path(@game_table, @first_goblin), params: { delta: -3 }

    assert_response :not_found
    sign_in @player
    patch game_table_npc_hit_points_path(@game_table, @goblin), params: { delta: -3 }
    assert_response :not_found
    assert_equal 7, @first_goblin.reload.hit_points["current"]
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  # What a change of its hit points replaces: in its window (npc-<id>), on each of its tokens (token-<id>), with the
  # values and states of its card in the game master's window of actions
  def vitals_targets(owner_key, token: false)
    targets = ["#{owner_key}-hit-points", "#{owner_key}-hit-points-bar", "#{owner_key}-temporary-hit-points"]
    targets += ["combat-ring-#{owner_key}", "combat-bar-#{owner_key}"] if token
    targets += ["#{owner_key}-conditions"]
    return targets unless token

    token_id = owner_key.delete_prefix("token-")
    targets + ["turn-card-stats-#{token_id}", "turn-card-states-#{token_id}"]
  end

  def hit_points(max, current: max)
    { "current" => current, "max" => max }
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
