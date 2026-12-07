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
                                 "blocked" => %w[1,1 5,5], "blocked_sides" => ["2,2|3,2"])

    patch game_table_board_map_layout_path(@game_table), params: { layout: drawing.to_json }

    assert_response :ok
    layout = @crypt.reload.layout
    assert_equal ["2,2|3,2"], layout["blocked_sides"]
    assert_equal "water", layout["floors"]["2,2"]
    assert_equal ["chair"], layout["objects"].pluck("key")
    assert_equal %w[1,1], layout["blocked"]
    assert_equal 1, layout["tokens"].size, "the tokens where the game begins are kept"
    assert_equal 1, layout["events"].size
  end

  test "a saved drawing goes to the table and to the game master, without the blocked zones for the players" do
    sign_in @game_master
    drawing = crypt_layout.except("tokens").merge("blocked" => %w[2,2], "blocked_sides" => ["2,2|3,2"])

    assert_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_board_map_layout_path(@game_table), params: { layout: drawing.to_json }
    end
    sent = capture_turbo_stream_broadcasts(@game_table).find do |stream|
      stream["target"] == BoardLayoutSender::PLAYER_LAYOUT_ID
    end
    assert sent
    assert_not_includes sent.to_html, "&quot;blocked&quot;"
    assert_not_includes sent.to_html, "&quot;blocked_sides&quot;"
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

  test "a grid resized: saved, the tokens in play moved with the drawing, the board drawn again on every page" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    drawing = crypt_layout.except("tokens", "events")
    tokens = { "moved" => [{ "id" => goblin_token.id, "column" => 6, "row" => 6 }] }

    assert_turbo_stream_broadcasts(@game_table) do
      patch game_table_board_map_layout_path(@game_table),
            params: { layout: drawing.to_json, tokens: tokens.to_json, columns: 12, rows: 12 }
    end

    assert_response :ok
    assert_equal [12, 12], [@crypt.reload.columns, @crypt.rows]
    assert_equal [6, 6], [goblin_token.reload.column, goblin_token.row]
    assert_select "turbo-stream[target=#{BoardMapChanger::GAME_MASTER_BOARD_ID}]"
    sent = capture_turbo_stream_broadcasts(@game_table).map { |stream| stream["target"] }
    assert_includes sent, BoardMapChanger::PLAYER_BOARD_ID
  end

  test "a picture sent with the drawing: the map is played on it, the board drawn again" do
    sign_in @game_master
    drawing = crypt_layout.except("tokens").merge("mode" => "picture",
                                                  "picture" => MapTemplate.picture_settings_for(10))

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: drawing.to_json, picture: fixture_file_upload("map.png", "image/png") }

    assert_response :ok
    assert @crypt.reload.picture.attached?
    assert_equal "picture", @crypt.layout["mode"]
    assert_select "turbo-stream[target=#{BoardMapChanger::GAME_MASTER_BOARD_ID}]"
  end

  test "a file that is not a picture is refused, and nothing is saved" do
    sign_in @game_master
    drawing = crypt_layout.except("tokens").merge("mode" => "picture")

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: drawing.to_json, picture: fixture_file_upload("notes.txt", "text/plain") }

    assert_response :unprocessable_content
    assert_not @crypt.reload.picture.attached?
    assert_not_equal "picture", @crypt.layout["mode"]
  end

  test "a token in play dragged or shown in the editor: moved and shown at « Terminer »" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    tokens = { "moved" => [{ "id" => goblin_token.id, "column" => 1, "row" => 2 }],
               "shown" => [{ "id" => goblin_token.id, "hidden" => false }] }

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").to_json, tokens: tokens.to_json }

    assert_response :ok
    goblin_token.reload
    assert_equal [1, 2, false], [goblin_token.column, goblin_token.row, goblin_token.hidden?]
  end

  test "during the turns, a token shown in the editor joins the order; one taken away on its turn passes it on" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    wolf_token = @crypt.board_tokens.create!(character: @game_table.npcs.create!(kind: :monster, name: "Loup"),
                                             column: 7, row: 7, hidden: false, turn_position: 0)
    turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: wolf_token)
    player = @game_table.participations.find_by(user: @player)

    assert_turbo_stream_broadcasts([@game_table, player]) do
      patch game_table_board_map_layout_path(@game_table),
            params: { layout: crypt_layout.except("tokens").to_json,
                      tokens: { "shown" => [{ "id" => goblin_token.id, "hidden" => false }] }.to_json }
    end
    assert_equal 1, goblin_token.reload.turn_position

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").to_json, tokens: { "removed" => [wolf_token.id] }.to_json }

    assert_equal goblin_token, turn_by_turn.reload.current_board_token
    assert_equal 0, goblin_token.reload.turn_position
  end

  test "reinforcements shown in the editor with initiative roll, and the game master gets their keys to show them" do
    sign_in @game_master
    @game_table.sheet_template.update!(character_fields: @game_table.sheet_template.character_fields.merge(
      "dice_rolls" => { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    ))
    goblin_token = @crypt.board_tokens.sole
    @game_table.create_turn_by_turn!(status: :running, with_initiative: true)

    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_board_map_layout_path(@game_table),
            params: { layout: crypt_layout.except("tokens").to_json,
                      tokens: { "shown" => [{ "id" => goblin_token.id, "hidden" => false }] }.to_json }
    end
    strip = strips.find { |stream| stream["target"] == "game-room-combat-strip" }

    assert goblin_token.reload.initiative
    assert_equal "token-#{goblin_token.id}",
                 strip.at_css("[data-combat-strip-fresh-rolls-value]")["data-combat-strip-fresh-rolls-value"]
  end

  test "a player character put in the editor during a preparation with initiative: its player rolls, not the server" do
    sign_in @game_master
    @game_table.sheet_template.update!(character_fields: @game_table.sheet_template.character_fields.merge(
      "dice_rolls" => { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    ))
    aria = @game_table.characters.find_by(name: "Aria")
    @game_table.create_turn_by_turn!(with_initiative: true)

    own_stream = capture_turbo_stream_broadcasts([@game_table, aria.participation]) do
      patch game_table_board_map_layout_path(@game_table),
            params: { layout: crypt_layout.except("tokens").to_json,
                      tokens: { "added" => [{ "character_id" => aria.id, "column" => 2, "row" => 3 }] }.to_json }
    end

    assert_nil @crypt.board_tokens.find_by(character: aria).initiative
    prompt = own_stream.find { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID }
    assert prompt.at_css("dialog")
  end

  test "a player character taken away in the editor while its roll is awaited: the window of its player closes" do
    sign_in @game_master
    @game_table.sheet_template.update!(character_fields: @game_table.sheet_template.character_fields.merge(
      "dice_rolls" => { "initiative" => { "label" => "Initiative", "sides" => 20 } }
    ))
    aria = @game_table.characters.find_by(name: "Aria")
    aria_token = @crypt.board_tokens.create!(character: aria, column: 2, row: 3, hidden: false)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call

    own_stream = capture_turbo_stream_broadcasts([@game_table, aria.participation]) do
      patch game_table_board_map_layout_path(@game_table),
            params: { layout: crypt_layout.except("tokens").to_json, tokens: { "removed" => [aria_token.id] }.to_json }
    end

    prompt = own_stream.find { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID }
    assert_nil prompt.at_css("dialog")
  end

  test "« Terminer » on a new map during a fight: the players' strips are drawn once they see the map" do
    sign_in @game_master
    aria = @game_table.characters.find_by(name: "Aria")
    new_map = @game_table.game_maps.create!(name: "Grotte", columns: 10, rows: 10,
                                            layout: crypt_layout.except("tokens"))
    BoardMapChanger.new(@game_table, new_map, shown: false).call
    aria_token = new_map.board_tokens.create!(character: aria, column: 2, row: 3, hidden: false, turn_position: 0)
    @game_table.create_turn_by_turn!(status: :running, current_board_token: aria_token)

    own_stream = capture_turbo_stream_broadcasts([@game_table, aria.participation]) do
      patch game_table_board_map_layout_path(@game_table), params: { layout: crypt_layout.except("tokens").to_json }
    end

    strip = own_stream.reverse.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert strip.at_css("[data-group-key='character-#{aria.id}'][data-current]"), "in the fight, her turn"
  end

  test "a « Terminer » refused leaves the order as it was" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    @game_table.create_turn_by_turn!(status: :running)
    tokens = { "shown" => [{ "id" => goblin_token.id, "hidden" => false }], "moved" => [{ "id" => 0 }] }

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").to_json, tokens: tokens.to_json }

    assert_response :unprocessable_content
    assert_nil goblin_token.reload.turn_position
    assert goblin_token.hidden?
  end

  test "a token moved onto a cell taken meanwhile is refused, and nothing is saved" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    wolf = @game_table.npcs.create!(kind: :monster, name: "Loup")
    @crypt.board_tokens.create!(character: wolf, column: 7, row: 7)
    tokens = { "moved" => [{ "id" => goblin_token.id, "column" => 7, "row" => 7 }] }

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").merge("blocked" => %w[2,2]).to_json, tokens: tokens.to_json }

    assert_response :unprocessable_content
    assert_equal [5, 5], [goblin_token.reload.column, goblin_token.row]
    assert_nil @crypt.reload.layout["blocked"]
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

  test "the game master drags a trap: it moves, each page gets the map again" do
    sign_in @game_master

    assert_turbo_stream_broadcasts(@game_table) do
      patch game_table_board_map_event_move_path(@game_table), params: { column: 4, row: 4, to_column: 6, to_row: 2 }
    end

    assert_response :no_content
    assert_equal [6, 2], @crypt.reload.layout["events"].first.values_at("column", "row")
  end

  test "a trap is not moved outside the grid, onto another trap, nor from an empty cell" do
    @crypt.update!(layout: @crypt.layout.merge("events" => @crypt.layout["events"] +
                                                 [{ "key" => "hidden_pit", "column" => 1, "row" => 1, "hidden" => true }]))
    sign_in @game_master

    patch game_table_board_map_event_move_path(@game_table), params: { column: 4, row: 4, to_column: 10, to_row: 2 }
    assert_response :unprocessable_content
    patch game_table_board_map_event_move_path(@game_table), params: { column: 4, row: 4, to_column: 1, to_row: 1 }
    assert_response :unprocessable_content
    patch game_table_board_map_event_move_path(@game_table), params: { column: 7, row: 7, to_column: 2, to_row: 2 }
    assert_response :not_found
    assert_equal [4, 4], @crypt.reload.layout["events"].first.values_at("column", "row")
  end

  test "a player never moves a trap" do
    sign_in @player
    patch game_table_board_map_event_move_path(@game_table), params: { column: 4, row: 4, to_column: 6, to_row: 2 }

    assert_response :not_found
    assert_equal [4, 4], @crypt.reload.layout["events"].first.values_at("column", "row")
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
    assert_select "[data-room-map-editor-target=editor]", count: 0
    assert_select "button[data-action='room-map-editor#open']", count: 0
  end

  test "the map editor of the room opens from the bar and loads its tools that build only then" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "button[data-action='room-map-editor#open'][aria-label='Éditeur de carte']"
    assert_select "[data-room-map-editor-target=editor][hidden] turbo-frame#room-map-editor-build[loading=lazy]"
    assert_select "[data-room-map-editor-target=editor] button[data-tool-kind=floor]", count: 0

    get game_table_board_map_editor_path(@game_table)
    assert_response :ok
    assert_select "turbo-frame#room-map-editor-build button[data-tool-kind=floor][data-action='room-map-editor#chooseTool']"
    assert_select "#room-map-editor-panel-build button[data-tool-kind=side_blocker][data-action='room-map-editor#chooseTool']"
  end

  test "the map editor of the room offers every character of the players, their presence by a dot, like « Préparer »" do
    aria = @game_table.characters.pc.find_by!(name: "Aria")
    sign_in @game_master

    # Out of the room too (Anthony, 5 December): a turn by turn started while nobody is in the room needs their tokens
    get game_table_board_map_editor_path(@game_table)
    assert_select "li:not(.hidden):has(#map_editor-presence-#{aria.participation.id}:not([data-in-room]))" do
      assert_select "button[data-tool-kind=token][data-tool-key=?]", aria.id.to_s
    end

    aria.participation.update!(in_room: true)
    get game_table_board_map_editor_path(@game_table)
    assert_select "li:has(#map_editor-presence-#{aria.participation.id}[data-in-room]) button[data-tool-key=?]",
                  aria.id.to_s

    get edit_game_table_game_map_path(@game_table, @crypt)
    assert_select "[id^=map_editor-presence-]", count: 0
    assert_select "li:not(.hidden) button[data-tool-kind=token][data-tool-key=?]", aria.id.to_s
  end

  test "with no map on the board, the game master gets a new empty map put on it, to draw it in the editor" do
    BoardMapChanger.new(@game_table, nil).call
    sign_in @game_master

    assert_difference -> { @game_table.game_maps.count } do
      post game_table_board_map_path(@game_table), as: :turbo_stream
    end

    assert_response :ok
    new_map = @game_table.game_maps.order(:id).last
    assert_equal new_map, @game_table.reload.board_game_map
    assert_equal "Nouvelle carte", new_map.name
    assert new_map.drawn?
    assert_not @game_table.board_map_shown?
    assert_select "turbo-stream[target=#{BoardMapChanger::GAME_MASTER_BOARD_ID}] " \
                  "svg[data-room-map-editor-target=map][data-hidden-from-players=true]"
  end

  test "the players keep the message of an empty board until the game master finishes the new map" do
    BoardMapChanger.new(@game_table, nil).call
    sign_in @game_master
    post game_table_board_map_path(@game_table), as: :turbo_stream

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{BoardMapChanger::PLAYER_BOARD_ID} svg[data-room-board-target=map]", count: 0
    assert_select "##{BoardMapChanger::PLAYER_BOARD_ID}", text: /Le MJ n'a pas encore posé de carte/

    sign_in @game_master
    patch game_table_board_map_layout_path(@game_table), params: { layout: MapTemplate.new.layout.to_json }
    assert_response :ok
    assert @game_table.reload.board_map_shown?

    sign_in @player
    get game_table_path(@game_table)
    assert_select "##{BoardMapChanger::PLAYER_BOARD_ID} svg[data-room-board-target=map]"
  end

  test "a new map still hidden from the players is deleted when taken off the board (« Annuler »)" do
    BoardMapChanger.new(@game_table, nil).call
    sign_in @game_master
    post game_table_board_map_path(@game_table), as: :turbo_stream
    new_map = @game_table.reload.board_game_map

    delete game_table_board_map_path(@game_table), as: :turbo_stream

    assert_response :ok
    assert_nil @game_table.reload.board_game_map
    assert_not GameMap.exists?(new_map.id)
    assert @game_table.board_map_shown?
  end

  test "a map shown to the players stays in the maps of the table when taken off the board" do
    sign_in @game_master
    delete game_table_board_map_path(@game_table), as: :turbo_stream

    assert_nil @game_table.reload.board_game_map
    assert GameMap.exists?(@crypt.id)
  end

  test "a map already on the board is never replaced by a new empty one" do
    sign_in @game_master
    assert_no_difference -> { GameMap.count } do
      post game_table_board_map_path(@game_table), as: :turbo_stream
    end

    assert_response :ok
    assert_equal @crypt, @game_table.reload.board_game_map
  end

  test "a player never puts a new map on the board" do
    sign_in @player
    assert_no_difference -> { GameMap.count } do
      post game_table_board_map_path(@game_table), as: :turbo_stream
    end
    assert_response :not_found
  end

  test "a grid made smaller takes the starting tokens away, and every token in play left outside the grid" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    @crypt.update!(columns: 20, rows: 20, layout: @crypt.layout.merge("floors" => { "15,15" => "room" }))
    @crypt.board_tokens.create!(character: @game_table.characters.pc.sole, column: 15, row: 15, hidden: false)

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: crypt_layout.except("tokens").to_json, columns: 10, rows: 10, tokens: {}.to_json }

    assert_response :ok
    assert_equal [10, 10], [@crypt.reload.columns, @crypt.rows]
    assert_nil @crypt.layout["tokens"]
    assert_equal [goblin_token.id], @crypt.board_tokens.ids
  end

  test "a token in play on a zone painted blocked is taken away; a moved token without its cell is refused" do
    sign_in @game_master
    goblin_token = @crypt.board_tokens.sole
    drawing = crypt_layout.except("tokens").merge("blocked" => %w[5,5])
    patch game_table_board_map_layout_path(@game_table),
          params: { layout: drawing.to_json, tokens: { moved: [{ id: goblin_token.id, column: 2, row: 2 }] }.to_json }
    assert_response :ok
    assert_equal [2, 2], goblin_token.reload.values_at(:column, :row)

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: drawing.merge("blocked" => %w[2,2]).to_json, tokens: {}.to_json }
    assert_response :ok
    assert_empty @crypt.board_tokens.reload

    patch game_table_board_map_layout_path(@game_table),
          params: { layout: drawing.to_json, tokens: { moved: [{ id: 0 }] }.to_json }
    assert_response :unprocessable_content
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
