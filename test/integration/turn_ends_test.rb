require "test_helper"

# « Fin de tour » of a player (decisions of 3 December): on the turn of their character or of one of its companions,
# the turn goes to the next fighter, as « Tour suivant » of the game master; never the turn of another, and a turn
# already moved on changes nothing
class TurnEndsTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @other_player = create_user("autre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                                   "step" => 0.5, "section" => "Classe" }
    sheet_template.character_fields["grid"] = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_fight
  end

  test "on the turn of their character, a player ends it: the turn goes to the next fighter" do
    start_the_turns(@aria_token)
    sign_in @player

    post game_table_turn_end_path(@game_table), params: { from: @aria_token.id }, as: :turbo_stream

    assert_response :ok
    assert_equal @wolf_token.id, @game_table.reload.turn_by_turn.current_board_token_id
    assert_select "turbo-stream[action=replace][target=#{TurnCardsHelper::PLAYER_ORDER_ID}]"
    assert_select "turbo-stream[action=replace][target=#{TurnCardsHelper::PLAYER_MIDDLE_ID}]"
  end

  test "a hit waiting for its damage keeps the turn: the player rolls them first" do
    start_the_turns(@aria_token)
    line = @game_table.chat_messages.create!(kind: "event", event_key: "weapon_attack_hit",
                                             event_params: { damage_pending: true, attacker_token_id: @aria_token.id,
                                                             attacker: "Aria", target: "Gobelin", weapon: "Dague",
                                                             to_hit: 15 })
    sign_in @player

    post game_table_turn_end_path(@game_table), params: { from: @aria_token.id }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal @aria_token.id, @game_table.reload.turn_by_turn.current_board_token_id

    line.update!(undone_at: Time.current)
    post game_table_turn_end_path(@game_table), params: { from: @aria_token.id }, as: :turbo_stream
    assert_equal @wolf_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "on the turn of a companion, its player ends it too" do
    start_the_turns(@wolf_token)
    sign_in @player

    post game_table_turn_end_path(@game_table), params: { from: @wolf_token.id }, as: :turbo_stream

    assert_equal @goblin_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "never the turn of a creature nor of another player's character" do
    start_the_turns(@goblin_token)
    sign_in @player
    post game_table_turn_end_path(@game_table), params: { from: @goblin_token.id }, as: :turbo_stream
    assert_response :not_found

    @game_table.turn_by_turn.update!(current_board_token: @aria_token)
    sign_in @other_player
    post game_table_turn_end_path(@game_table), params: { from: @aria_token.id }, as: :turbo_stream
    assert_response :not_found
    assert_equal @aria_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "a turn already moved on (a second click, the game master quicker) changes nothing" do
    start_the_turns(@goblin_token)
    sign_in @player

    post game_table_turn_end_path(@game_table), params: { from: @aria_token.id }, as: :turbo_stream

    assert_response :ok
    assert_equal @goblin_token.id, @game_table.reload.turn_by_turn.current_board_token_id
  end

  test "the panel of the turn has « Fin de tour », and the moves say whether something is left to use" do
    start_the_turns(@aria_token)
    sign_in @player

    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card form[action='#{game_table_turn_end_path(@game_table)}']" do
      assert_select "input[name=from][value='#{@aria_token.id}']", visible: :all
      assert_select "button", text: "Finir mon tour"
    end
    assert_select "#turn-card-walk-#{@aria_token.id}[data-turn-left]"

    @aria_token.update!(movement_spent: 6)
    get game_table_path(@game_table)
    assert_select "#turn-card-walk-#{@aria_token.id}:not([data-turn-left])"
  end

  private

  def build_the_fight
    aria = @game_table.participations.create!(user: @player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                         sheet: { "speed" => 9 })
    @game_table.participations.create!(user: @other_player, role: :player)
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: aria)
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false, turn_position: 1)
    @wolf_token = tavern.board_tokens.create!(character: wolf, column: 2, row: 1, hidden: false, turn_position: 2)
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 8, row: 8, hidden: false, turn_position: 3)
  end

  def start_the_turns(token)
    @game_table.create_turn_by_turn!(status: :running, with_initiative: false, current_board_token: token)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
