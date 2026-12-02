require "test_helper"

# What the turn by turn shows someone, asked again by their page after a lost connection: the strip, the window of the
# roll for a player, the initiative of the panel « Dés »
class TurnByTurnStatesTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    aria = @game_table.participations.create!(user: @player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
  end

  test "a player gets their strip, the window of their roll still awaited and the initiative of « Dés »" do
    sign_in @player

    get game_table_turn_by_turn_state_path(@game_table), as: :turbo_stream

    assert_response :ok
    assert_select "turbo-stream[target=game-room-combat-strip] template [data-combat-strip-state-value=preparing]"
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}] template dialog"
    assert_select "turbo-stream[target=#{GameRoomDiceHelper::INITIATIVE_ID}]"
  end

  test "the game master gets their strip, never the window of a player" do
    sign_in @game_master

    get game_table_turn_by_turn_state_path(@game_table), as: :turbo_stream

    assert_select "turbo-stream[target=game-room-combat-strip] template [data-combat-strip-state-value=preparing]"
    assert_select "turbo-stream[target=#{GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID}]", count: 0
  end

  test "someone who is not at the table gets nothing" do
    sign_in create_user("autre")

    get game_table_turn_by_turn_state_path(@game_table), as: :turbo_stream

    assert_response :not_found
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
