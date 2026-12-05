require "test_helper"
require "turbo/broadcastable/test_helper"

# The conditions of the fighters (FighterConditions, GameTables::CharacterConditionsController,
# GameTables::BoardTokens::ConditionsController): saved like the hit points, for a player's character by the game
# master or its player and sent to the whole table, for a creature by the game master alone and sent to them
class FighterConditionsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  CONDITIONS = [
    { "key" => "blinded", "label" => "Aveuglé", "description" => "Vous ne voyez rien." },
    { "key" => "prone", "label" => "À terre", "description" => "Vous rampez." }
  ].freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @other_player = create_user("autre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(character_fields: sheet_template.character_fields.merge("conditions" => CONDITIONS))
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @character = create_character(@player, "Aria")
    create_character(@other_player, "Bran")
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, @tavern).call
    @first_goblin = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    @second_goblin = @tavern.board_tokens.create!(character: @goblin, column: 2, row: 1)
  end

  test "a player adds a condition to their character, the whole table gets its list" do
    sign_in @player

    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      post game_table_character_vital_conditions_path(@game_table, @character), params: { key: "prone" },
                                                                                as: :turbo_stream
    end

    assert_response :ok
    assert_equal ["prone"], @character.reload.conditions
    assert_includes broadcasts.map { |stream| stream["target"] }, "character-#{@character.id}-conditions"
    assert_includes broadcasts.map { |stream| stream["target"] }, "character-#{@character.id}-story-stats"
    assert_includes broadcasts.map { |stream| stream["target"] }, "character-#{@character.id}-story-badges"
    assert_select "turbo-stream[target=character-#{@character.id}-conditions] button[title=?]", "Vous rampez.",
                  text: "À terre"
  end

  test "a condition is added once, in the order added, and removed by its key" do
    sign_in @game_master
    %w[prone blinded prone].each do |key|
      post game_table_character_vital_conditions_path(@game_table, @character), params: { key: }, as: :turbo_stream
    end
    assert_equal %w[prone blinded], @character.reload.conditions

    delete game_table_character_vital_condition_path(@game_table, @character, "prone"), as: :turbo_stream

    assert_response :ok
    assert_equal ["blinded"], @character.reload.conditions
  end

  test "a condition the template does not declare is refused" do
    sign_in @player

    post game_table_character_vital_conditions_path(@game_table, @character), params: { key: "flying" },
                                                                              as: :turbo_stream

    assert_response :unprocessable_content
    assert_empty @character.reload.conditions
  end

  test "a player cannot change the conditions of another player's character" do
    sign_in @other_player

    post game_table_character_vital_conditions_path(@game_table, @character), params: { key: "prone" },
                                                                              as: :turbo_stream

    assert_response :not_found
    assert_empty @character.reload.conditions
  end

  test "the game master blinds one goblin, the other is left alone, the game master alone is told" do
    sign_in @game_master

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        post game_table_board_token_conditions_path(@game_table, @first_goblin), params: { key: "blinded" },
                                                                                 as: :turbo_stream
      end
      assert_equal(["token-#{@first_goblin.id}-conditions"], game_master_broadcasts.map { |stream| stream["target"] })
    end

    assert_response :ok
    assert_empty players_broadcasts
    assert_equal ["blinded"], @first_goblin.reload.conditions
    assert_empty @second_goblin.reload.conditions
  end

  test "a character one of a kind keeps its conditions on itself" do
    innkeeper = @game_table.characters.create!(kind: :npc, name: "Aubergiste", one_of_a_kind: true)
    token = @tavern.board_tokens.create!(character: innkeeper, column: 3, row: 1)
    sign_in @game_master

    post game_table_board_token_conditions_path(@game_table, token), params: { key: "prone" }, as: :turbo_stream
    delete game_table_board_token_condition_path(@game_table, token, "blinded"), as: :turbo_stream

    assert_equal ["prone"], innkeeper.reload.conditions
    assert_empty token.reload.conditions
  end

  test "a player cannot change the conditions of a creature" do
    sign_in @player

    post game_table_board_token_conditions_path(@game_table, @first_goblin), params: { key: "prone" }, as: :turbo_stream

    assert_response :not_found
    assert_empty @first_goblin.reload.conditions
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  def create_character(user, name)
    participation = @game_table.participations.create!(user: user, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: name,
                                    sheet: { "class" => "Mage" })
  end
end
