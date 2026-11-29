require "test_helper"
require "turbo/broadcastable/test_helper"

# The map of the board in the game room, changed by the game master (decisions of 29 November): its drawing in the
# map editor of the room, saved at « Terminer », and its traps shown or hidden from the menu of their cell. The drawing
# of the map of the table changes for good, and every page of the table follows
class RoomMapToolsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  PIT = { "key" => "hidden_pit", "label" => "Fosse cachée", "description" => "1d6 dégâts contondants." }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = SheetTemplate.create!(name: "Fantasy", locale: "fr", character_fields: { "map_events" => [PIT] })
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: sheet_template).call
    @game_table.finish_creation!
    @game_table.participations.create!(user: @player, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @goblin = @game_table.npcs.create!(kind: :monster, name: "Gobelin")
    @crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: crypt_layout)
    BoardMapChanger.new(@game_table, @crypt).call
  end

  test "the game master saves the drawing he changed: floors, objects, blocked zones, never under a starting token" do
    sign_in @game_master
    drawing = crypt_layout.except("tokens")
                          .merge("floors" => crypt_layout["floors"].merge("2,2" => "water"),
                                 "objects" => [{ "key" => "chair", "column" => 3, "row" => 3, "rotation" => 0 }],
                                 "blocked" => %w[1,1 5,5])

    patch game_table_board_map_layout_path(@game_table), params: { layout: drawing.to_json }

    assert_response :ok
    layout = @crypt.reload.layout
    assert_equal "water", layout["floors"]["2,2"]
    assert_equal ["chair"], layout["objects"].pluck("key")
    assert_equal %w[1,1], layout["blocked"]
    assert_equal 1, layout["tokens"].size, "the tokens where the game begins are kept"
    assert_equal 1, layout["events"].size
  end

  test "a saved drawing goes to the table and to the game master, without the blocked zones for the players" do
    sign_in @game_master
    drawing = crypt_layout.except("tokens").merge("blocked" => %w[2,2])

    assert_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_board_map_layout_path(@game_table), params: { layout: drawing.to_json }
    end
    sent = capture_turbo_stream_broadcasts(@game_table).find do |stream|
      stream["target"] == BoardLayoutSender::PLAYER_LAYOUT_ID
    end
    assert sent
    assert_not_includes sent.to_html, "&quot;blocked&quot;"
  end

  test "the traps put or taken away in the editor are saved with the drawing" do
    sign_in @game_master
    events = [{ "key" => "hidden_pit", "column" => 7, "row" => 7, "hidden" => true }]

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").merge("events" => events).to_json }

    assert_response :ok
    assert_equal events, @crypt.reload.layout["events"]
  end

  test "the tokens in play put or taken away in the editor: hidden at first, all or nothing" do
    sign_in @game_master
    played = @crypt.board_tokens.first
    wolf = @game_table.npcs.create!(kind: :monster, name: "Loup")
    tokens = { "added" => [{ "character_id" => wolf.id, "column" => 2, "row" => 3 }], "removed" => [played.id] }

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").to_json, tokens: tokens.to_json }

    assert_response :ok
    assert_select "turbo-stream[target=#{BoardTokensSender::GAME_MASTER_TOKENS_ID}]"
    placed = @crypt.board_tokens.reload.sole
    assert_equal [wolf, 2, 3, true], [placed.character, placed.column, placed.row, placed.hidden?]

    taken = { "added" => [{ "character_id" => wolf.id, "column" => 2, "row" => 3 }], "removed" => [] }
    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").merge("blocked" => %w[9,9]).to_json, tokens: taken.to_json }

    assert_response :unprocessable_content
    assert_equal 1, @crypt.board_tokens.count
    assert_nil @crypt.reload.layout["blocked"], "the drawing is not saved either"
  end

  test "a drawing the validator refuses, or that is not JSON, is not saved" do
    sign_in @game_master
    refused = crypt_layout.merge("floors" => { "99,1" => "room" })

    patch game_table_board_map_layout_path(@game_table), params: { layout: refused.to_json }
    assert_response :unprocessable_content
    patch game_table_board_map_layout_path(@game_table), params: { layout: "{" }
    assert_response :unprocessable_content
    assert_equal crypt_layout["floors"], @crypt.reload.layout["floors"]
  end

  test "the game master shows a trap to the players, and hides it again" do
    sign_in @game_master

    patch game_table_board_map_event_path(@game_table), params: { column: 4, row: 4, hidden: "false" }
    assert_response :no_content
    assert_equal false, @crypt.reload.layout["events"].first["hidden"]

    sign_in @player
    get game_table_path(@game_table)
    assert_equal 1, player_layout["events"].size

    sign_in @game_master
    patch game_table_board_map_event_path(@game_table), params: { column: 4, row: 4, hidden: "true" }
    sign_in @player
    get game_table_path(@game_table)
    assert_nil player_layout["events"]
  end

  test "no trap on the cell is not found" do
    sign_in @game_master
    patch game_table_board_map_event_path(@game_table), params: { column: 1, row: 1, hidden: "false" }
    assert_response :not_found
  end

  test "a player changes nothing on the map, and gets no editor" do
    sign_in @player
    patch game_table_board_map_layout_path(@game_table), params: { layout: crypt_layout.to_json }
    assert_response :not_found

    sign_in @player
    patch game_table_board_map_event_path(@game_table), params: { column: 4, row: 4, hidden: "false" }
    assert_response :not_found

    sign_in @player
    get game_table_path(@game_table)
    assert_select "[data-room-map-tools-target=editor]", count: 0
    assert_select "button[data-action='room-map-tools#open']", count: 0
  end

  test "the map editor of the room opens from the bar and loads its tools that build only then" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "button[data-action='room-map-tools#open'][aria-label='Éditeur de carte']"
    assert_select "[data-room-map-tools-target=editor][hidden] turbo-frame#room-map-editor-build[loading=lazy]"
    assert_select "[data-room-map-tools-target=editor] button[data-tool-kind=blocker]"
    assert_select "[data-room-map-tools-target=editor] button[data-tool-kind=floor]", count: 0

    get game_table_board_map_editor_path(@game_table)
    assert_response :ok
    assert_select "turbo-frame#room-map-editor-build button[data-tool-kind=floor][data-action='room-map-tools#chooseTool']"
  end

  private

  def crypt_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors,
                                    "tokens" => [{ "character_id" => @goblin.id, "column" => 5, "row" => 5 }],
                                    "events" => [{ "key" => "hidden_pit", "column" => 4, "row" => 4, "hidden" => true }])
  end

  def player_layout
    JSON.parse(css_select("#game-room-board-player svg[data-room-board-target=map]").first["data-map-preview-layout-value"])
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
