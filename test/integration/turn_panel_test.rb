require "test_helper"

# The panel of the turn of a player (game_rooms/_turn_panel, decisions of 3 December): above the strip of the fighters,
# only on the turn of their character or of one of its companions, with what is left of its moves; nothing otherwise
class TurnPanelTest < ActionDispatch::IntegrationTest
  GRID = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed", "npc_speed_from" => "speed" }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @sheet_template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                                    "step" => 0.5, "section" => "Classe" }
    @sheet_template.character_fields["grid"] = GRID
    @sheet_template.npc_fields = { "fields" => [{ "key" => "speed", "label" => "Vitesse (m)", "type" => "number" }] }
    @sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: @sheet_template,
                                    template_snapshot: @sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_board
  end

  test "on the turn of their character, a player sees what is left of its moves above the strip" do
    start_the_turns(@aria_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-combat-strip #game-room-turn-panel" do
      assert_select "h2", text: "Votre tour"
      assert_select "#turn-movement-#{@aria_token.id}[data-remaining-cells='6'][data-next-diagonal-doubled=false]",
                    text: /9 m sur 9 m/
    end
  end

  test "on the turn of a companion, its own speed, under its name" do
    start_the_turns(@wolf_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-turn-panel h2", text: "Tour de Loup"
    assert_select "#turn-movement-#{@wolf_token.id}", text: /12 m sur 12 m/
  end

  test "no panel on the turn of another, during the preparation, nor for the game master" do
    start_the_turns(@goblin_token)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0

    @game_table.turn_by_turn.update!(status: :preparing, current_board_token: nil)
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0

    @game_table.turn_by_turn.update!(status: :running, current_board_token: @aria_token)
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0
  end

  test "no panel when the template names no speed: the panel has nothing to show yet" do
    @sheet_template.character_fields["grid"] = GRID.except("speed_from")
    @sheet_template.save!
    start_the_turns(@aria_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-turn-panel", count: 0
  end

  test "a drop on its turn sends the player what is left of its moves" do
    start_the_turns(@aria_token)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 3 }

    assert_response :ok
    assert_select "turbo-stream[action=replace][target=turn-movement-#{@aria_token.id}] template" do
      assert_select "[data-remaining-cells='4']", text: /6 m sur 9 m/
    end
  end

  private

  def build_the_board
    aria = @game_table.participations.create!(user: @player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                         sheet: { "speed" => 9 })
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: aria,
                                          sheet: { "speed" => 12 })
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    @wolf_token = tavern.board_tokens.create!(character: wolf, column: 2, row: 1, hidden: false)
    @goblin_token = tavern.board_tokens.create!(character: goblin, column: 8, row: 8, hidden: false)
  end

  def start_the_turns(token)
    @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
