require "test_helper"

class TurnByTurnsTest < ActionDispatch::IntegrationTest
  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @wolf_token = tavern.board_tokens.create!(character: wolf, column: 1, row: 1, hidden: false)
  end

  test "the game master starts the turn by turn with initiative: the shown creatures roll, the strip comes back alone" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream

    assert_predicate @game_table.reload.turn_by_turn, :preparing?
    assert @wolf_token.reload.initiative
    assert_select "turbo-stream[action=replace][target=game-room-combat-strip] template" do
      assert_select "[data-combat-strip-state-value=preparing][data-combat-strip-with-rolls-value=true]" \
                    "[data-combat-strip-just-rolled-value=true][data-combat-strip-initiative-sides-value='20']"
      assert_select "[data-initiative-mark][data-final='#{@wolf_token.initiative}']"
    end
  end

  test "without JavaScript, the room is loaded again, without the shuffle" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }

    assert_redirected_to game_table_path(@game_table)
    follow_redirect!
    assert_select "[data-combat-strip-state-value=preparing][data-combat-strip-just-rolled-value=false]"
  end

  test "without initiative, nobody rolls" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }

    assert_not @game_table.reload.turn_by_turn.with_initiative
    assert_nil @wolf_token.reload.initiative
  end

  test "starting again keeps the turn by turn already started" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }
    first = @game_table.reload.turn_by_turn

    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }

    assert_redirected_to game_table_path(@game_table)
    assert_equal first, @game_table.reload.turn_by_turn
  end

  test "the game master ends the turn by turn: the order and the initiatives are cleared" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }

    delete game_table_turn_by_turn_path(@game_table), as: :turbo_stream

    assert_select "turbo-stream[target=game-room-combat-strip] [data-combat-strip-state-value='']"
    assert_nil @game_table.reload.turn_by_turn
    assert_equal [nil, nil], @wolf_token.reload.values_at(:initiative, :turn_position)
  end

  test "a player neither starts nor ends a turn by turn" do
    sign_in @player
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }
    assert_response :not_found

    sign_in @player
    delete game_table_turn_by_turn_path(@game_table)
    assert_response :not_found
    assert_nil @game_table.reload.turn_by_turn
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
