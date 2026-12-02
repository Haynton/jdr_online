require "test_helper"
require "turbo/broadcastable/test_helper"

# An attack of a creature rolled by the game master from its quick sheet (GameTables::BoardTokens::AttackRollsController,
# DiceRolls::CreatureAttackRecorder): to hit or its damage, rolled by the server, in the feed of the game master alone
class CreatureAttackRollsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  NPC_FIELDS = { "fields" => [
    { "key" => "attacks", "label" => "Attaques", "type" => "attacks", "section" => "Combat" }
  ] }.freeze
  ATTACKS = [
    { "name" => "Morsure", "to_hit" => 4, "damage" => "1d6+2 perforants", "range" => "Allonge 1,50 m" },
    { "name" => "Coup de queue", "to_hit" => 2, "damage" => "1 contondant" }
  ].freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: NPC_FIELDS)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup", sheet: { "attacks" => ATTACKS })
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, tavern).call
    @token = tavern.board_tokens.create!(character: wolf, column: 1, row: 1)
  end

  test "the game master rolls to hit, for their eyes only" do
    sign_in @game_master

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      post game_table_board_token_attack_roll_path(@game_table, @token), params: { attack: 0, part: "hit" }
    end

    assert_response :ok
    line = @game_table.chat_messages.last
    assert_equal "creature_attack_rolled", line.event_key
    assert line.game_master_only?
    assert_equal ["Loup", "Morsure", "1d20+4"], line.event_params.values_at("creature", "attack", "notation")
    assert_includes 5..24, line.event_params["total"]
    assert_empty players_broadcasts
    assert_select "turbo-stream[action=append][target=#{ChatMessage::FEED_TARGET}]", text: /Morsure, pour toucher/
  end

  test "the game master rolls the damage, with its kind as written" do
    sign_in @game_master

    post game_table_board_token_attack_roll_path(@game_table, @token), params: { attack: 0, part: "damage" }

    line = @game_table.chat_messages.last
    assert_equal "creature_damage_rolled", line.event_key
    assert_equal %w[1d6+2 perforants], line.event_params.values_at("notation", "damage_kind")
    assert_includes 3..8, line.event_params["total"]
  end

  test "a fixed damage is not rolled, an unknown attack or part is not found" do
    sign_in @game_master

    post game_table_board_token_attack_roll_path(@game_table, @token), params: { attack: 1, part: "damage" }
    assert_response :unprocessable_content

    [[2, "hit"], [-1, "hit"], ["deux", "hit"], [0, "critical"]].each do |attack, part|
      post game_table_board_token_attack_roll_path(@game_table, @token), params: { attack:, part: }
      assert_response :not_found, [attack, part].inspect
    end
    assert_empty @game_table.chat_messages
  end

  test "a player cannot roll the attacks of a creature" do
    sign_in @player

    post game_table_board_token_attack_roll_path(@game_table, @token), params: { attack: 0, part: "hit" }

    assert_response :not_found
    assert_empty @game_table.chat_messages
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
