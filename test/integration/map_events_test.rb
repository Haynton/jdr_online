require "test_helper"
require "turbo/broadcastable/test_helper"

# The events of the game of a table (its traps, character_fields.map_events) on its maps: put in the map editor of a
# map of the table, never of « Mes cartes »; shown on the board to the players only when the game master shows them;
# a player's token that walks on one tells the game master alone, with its rule
class MapEventsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  PIT = { "key" => "hidden_pit", "label" => "Fosse cachée",
          "description" => "Chute de 3 mètres : 1d6 dégâts contondants." }.freeze
  NET = { "key" => "falling_net", "label" => "Filet tombant", "description" => "Dextérité DD 10 ou entravé." }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = SheetTemplate.create!(name: "Fantasy", locale: "fr",
                                           character_fields: { "map_events" => [PIT, NET] })
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: sheet_template).call
    @game_table.finish_creation!
    @aria = @game_table.participations.create!(user: @player, role: :player)
                       .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "the editor of a map of the table lists the events of its game; a map of « Mes cartes » none" do
    game_map = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: room_layout)
    sign_in @game_master

    get edit_game_table_game_map_path(@game_table, game_map)
    assert_select "#map-editor-panel-scene details summary", text: /Événements et pièges/
    assert_select "button[data-tool-kind=event][data-tool-key=hidden_pit]", text: /Fosse cachée.*Chute de 3 mètres/m
    editor = css_select("main[data-controller=map-editor]").first
    assert_equal({ "hidden_pit" => "Fosse cachée", "falling_net" => "Filet tombant" },
                 JSON.parse(editor["data-map-editor-event-labels-value"]))

    get edit_map_template_path(@game_master.map_templates.create!(name: "Taverne"))
    assert_select "button[data-tool-kind=event]", count: 0
  end

  test "an event of the game is kept on a cell; two on a cell, or outside the grid, are refused" do
    game_map = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: room_layout)
    sign_in @game_master

    patch game_table_game_map_layout_path(@game_table, game_map), params: { layout: with_events(pit_at(2, 1)).to_json }
    assert_response :no_content
    assert_equal [pit_at(2, 1)], game_map.reload.layout["events"]

    [[pit_at(1, 1), pit_at(1, 1)], [pit_at(10, 1)]].each do |events|
      patch game_table_game_map_layout_path(@game_table, game_map), params: { layout: with_events(*events).to_json }
      assert_response :unprocessable_content, events.inspect
    end
  end

  test "an event its game no longer declares goes at the next save, which is not refused" do
    game_map = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10,
                                             layout: with_events(pit_at(2, 1), net_at(3, 3)))
    @game_table.sheet_template.update!(character_fields: { "map_events" => [NET] })
    sign_in @game_master

    patch game_table_game_map_layout_path(@game_table, game_map),
          params: { layout: with_events(pit_at(2, 1), net_at(3, 3)).merge("blocked" => ["5,5"]).to_json }

    assert_response :no_content
    assert_equal [net_at(3, 3)], game_map.reload.layout["events"]
    assert_equal ["5,5"], game_map.layout["blocked"]
  end

  test "a map of « Mes cartes » holds no event: it belongs to no table, so to no game" do
    tavern = @game_master.map_templates.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)

    tavern.layout = with_events(pit_at(1, 1))
    assert_not tavern.valid?
    assert tavern.errors.of_kind?(:layout, :events_without_table)
  end

  test "a player sees on the board only the events the game master shows; the game master sees them all" do
    shown_net = NET.slice("key").merge("column" => 3, "row" => 3, "hidden" => false)
    crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10,
                                          layout: with_events(pit_at(2, 1), shown_net))
    BoardMapChanger.new(@game_table, crypt).call

    sign_in @player
    get game_table_path(@game_table)
    layout = board_layout("#game-room-board-player")
    assert_equal [shown_net], layout["events"]

    sign_in @game_master
    get game_table_path(@game_table)
    assert_equal 2, board_layout("#game-room-board-game-master")["events"].size
  end

  test "a player's token that walks on an event tells the game master alone, with its rule, every time" do
    crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: with_events(pit_at(2, 1)))
    BoardMapChanger.new(@game_table, crypt).call
    aria_token = crypt.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, aria_token), params: { column: 4, row: 1 }

    assert_response :ok
    line = @game_table.chat_messages.last
    assert_equal "map_event_triggered", line.event_key
    assert line.game_master_only?
    assert_equal({ "character" => "Aria", "event" => "Fosse cachée", "rule" => PIT["description"] }, line.event_params)
    assert_empty ChatMessage.feed_of(@game_table, game_master: false)
  end

  test "on a map played on a picture, an event crossed on the way tells the game master too" do
    picture_map = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10,
                                                layout: with_events(pit_at(2, 1)).merge("mode" => "picture"))
    BoardMapChanger.new(@game_table, picture_map).call
    aria_token = picture_map.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, aria_token), params: { column: 4, row: 1 }

    assert_response :ok
    assert_equal "map_event_triggered", @game_table.chat_messages.last&.event_key
  end

  test "leaving the cell of an event, or a token moved by the game master, tells nothing" do
    crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: with_events(pit_at(1, 1)))
    BoardMapChanger.new(@game_table, crypt).call
    aria_token = crypt.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)

    sign_in @player
    patch game_table_board_token_move_path(@game_table, aria_token), params: { column: 3, row: 1 }
    sign_in @game_master
    patch game_table_board_token_move_path(@game_table, aria_token), params: { column: 1, row: 1 }

    assert_response :ok
    assert_equal 0, @game_table.chat_messages.where(event_key: "map_event_triggered").count
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def with_events(*events)
    room_layout.merge("events" => events)
  end

  def net_at(column, row)
    { "key" => "falling_net", "column" => column, "row" => row, "hidden" => true }
  end

  def pit_at(column, row)
    { "key" => "hidden_pit", "column" => column, "row" => row, "hidden" => true }
  end

  def board_layout(board_id)
    JSON.parse(css_select("#{board_id} svg[data-room-board-target=map]").first["data-map-preview-layout-value"])
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
