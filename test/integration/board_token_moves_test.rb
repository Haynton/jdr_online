require "test_helper"
require "turbo/broadcastable/test_helper"

# A token dragged on the board (GameTables::BoardTokens::MovesController): the game master moves any token anywhere
# free; a player their character and its companions, only where a way leads without crossing a wall nor a blocked cell
class BoardTokenMovesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @aria = player_character(@player, "Aria")
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: walled_layout)
    BoardMapChanger.new(@game_table, @tavern).call
    @aria_token = @tavern.board_tokens.create!(character: @aria, column: 1, row: 1, hidden: false)
  end

  test "a player moves their character around a wall, live for the table and for the game master" do
    sign_in @player

    game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
        patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 8, row: 6 }
      end
      assert_equal 1, players_broadcasts.size
    end

    assert_response :ok
    assert_equal [8, 6], @aria_token.reload.values_at(:column, :row)
    assert_equal 1, game_master_broadcasts.size
  end

  test "a player's walk is kept until the next move, its way for the table, its cost for the game master alone" do
    sign_in @player

    game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
        patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }
      end
      assert_includes players_broadcasts.first.to_html, "&quot;walk&quot;:[[1,1],[2,1],[3,1],[4,1]]"
      assert_includes players_broadcasts.first.to_html, "&quot;walk_cost&quot;:null"
    end

    assert_equal({ "cells" => [[1, 1], [2, 1], [3, 1], [4, 1]], "cost" => 3 }, @aria_token.reload.last_walk)
    assert_includes game_master_broadcasts.first.to_html, "&quot;walk_cost&quot;:3"
  end

  test "during the turns, the trail of its walk goes when its next turn starts, from the board of the game master" do
    goblin_token = @tavern.board_tokens.create!(character: @goblin, column: 8, row: 8, hidden: false, turn_position: 1)
    @aria_token.update!(turn_position: 0)
    start_the_turns(goblin_token, speed: 9)
    @aria_token.update!(last_walk: { "cells" => [[0, 1], [1, 1]], "cost" => 1 })
    sign_in @game_master

    game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_next_turn_path(@game_table), as: :turbo_stream
    end

    assert_equal @aria_token.id, @game_table.turn_by_turn.reload.current_board_token_id
    assert_nil @aria_token.reload.last_walk
    tokens = game_master_broadcasts.find { |stream| stream["target"] == BoardTokensSender::GAME_MASTER_TOKENS_ID }
    assert_not_includes tokens.to_html, "&quot;walk_cost&quot;:1"
  end

  test "a token the game master moves leaves no walk behind" do
    @aria_token.update!(last_walk: { "cells" => [[0, 1], [1, 1]], "cost" => 1 })
    sign_in @game_master

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }

    assert_response :ok
    assert_nil @aria_token.reload.last_walk
  end

  test "a player never reaches a cell walled off, a blocked cell nor a cell outside the grid" do
    sign_in @player

    [[8, 1], [2, 2], [10, 1], ["deux", 1]].each do |column, row|
      patch game_table_board_token_move_path(@game_table, @aria_token), params: { column:, row: }
      assert_response :unprocessable_content, [column, row].inspect
    end
    assert_equal [1, 1], @aria_token.reload.values_at(:column, :row)
  end

  test "dropped on a hidden enemy, a player's token stops on the last free cell of its way, without telling why" do
    @tavern.board_tokens.create!(character: @goblin, column: 4, row: 1, hidden: true)
    sign_in @player

    players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }
    end

    assert_response :ok
    assert_equal [3, 1], @aria_token.reload.values_at(:column, :row)
    assert_select "turbo-stream[action=replace][target=game-room-board-tokens-player]"
    assert_select "turbo-stream[action=replace][target=game-room-board-own-tokens]"
    assert_not_includes players_broadcasts.first.to_html, "Gobelin"
  end

  test "a player's token goes around an enemy it sees, never through it" do
    @tavern.board_tokens.create!(character: @goblin, column: 3, row: 1, hidden: false)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }

    assert_response :ok
    assert_equal [4, 1], @aria_token.reload.values_at(:column, :row)
    assert_not_includes @aria_token.last_walk["cells"], [3, 1]
  end

  test "a player's token stops before an enemy hidden in its way, as if it bumped into it" do
    @tavern.board_tokens.create!(character: @goblin, column: 3, row: 1, hidden: true)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }

    assert_response :ok
    assert_equal [2, 1], @aria_token.reload.values_at(:column, :row)
    bump = @game_table.chat_messages.find_by!(event_key: "hidden_creature_bumped")
    assert bump.game_master_only
    assert_equal({ "character" => "Aria", "creature" => "Gobelin" }, bump.event_params)
  end

  test "a player's token goes around an NPC it sees" do
    innkeeper = @game_table.characters.create!(kind: :npc, name: "Aubergiste")
    @tavern.board_tokens.create!(character: innkeeper, column: 3, row: 1, hidden: false)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 4, row: 1 }

    assert_equal [4, 1], @aria_token.reload.values_at(:column, :row)
    assert_not_includes @aria_token.last_walk["cells"], [3, 1]
  end

  test "a player's token walks through an ally" do
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: @aria)
    @tavern.board_tokens.create!(character: wolf, column: 2, row: 1)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 3, row: 1 }

    assert_equal({ "cells" => [[1, 1], [2, 1], [3, 1]], "cost" => 2 }, @aria_token.reload.last_walk)
  end

  test "a player moves the companions of their character, never another token" do
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: @aria)
    wolf_token = @tavern.board_tokens.create!(character: wolf, column: 1, row: 3)
    other_token = @tavern.board_tokens.create!(character: player_character(create_user("autre"), "Brann"),
                                               column: 1, row: 5)
    goblin_token = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 7)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, wolf_token), params: { column: 2, row: 3 }
    assert_response :ok
    [other_token, goblin_token].each do |token|
      sign_in @player
      patch game_table_board_token_move_path(@game_table, token), params: { column: 3, row: 3 }
      assert_response :not_found
    end
  end

  test "the game master moves any token anywhere free, through walls and onto blocked cells" do
    goblin_token = @tavern.board_tokens.create!(character: @goblin, column: 0, row: 0)
    sign_in @game_master

    patch game_table_board_token_move_path(@game_table, goblin_token), params: { column: 2, row: 2 }
    assert_response :ok
    assert_select "turbo-stream[action=replace][target=game-room-board-tokens-game-master]"
    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 8, row: 1 }
    assert_equal [8, 1], @aria_token.reload.values_at(:column, :row)

    patch game_table_board_token_move_path(@game_table, goblin_token), params: { column: 8, row: 1 }
    assert_response :unprocessable_content
  end

  test "the room of a player knows which tokens it moves, and the walls that stop them, without drawing them" do
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: @aria)
    sign_in @player

    get game_table_path(@game_table)

    own_tokens = css_select("#game-room-board-own-tokens").first
    assert_equal [@aria.id, wolf.id], JSON.parse(own_tokens["data-movable-character-ids"])
    board = css_select("#game-room-board-player svg[data-room-board-target=map]").first
    assert_includes JSON.parse(board["data-blocked-sides"]), "4,1|5,1"
    assert_includes JSON.parse(board["data-blocked-cells"]), [2, 2]
    assert_not_includes board["data-map-preview-layout-value"], "blocked"
  end

  test "during the turns, a player moves only on the turn of their token" do
    goblin_token = @tavern.board_tokens.create!(character: @goblin, column: 8, row: 8, hidden: false)
    start_the_turns(goblin_token, speed: 9)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 3 }

    assert_response :unprocessable_content
    assert_equal [1, 1], @aria_token.reload.values_at(:column, :row)
  end

  test "on its turn, a player's token walks its speed over several drops, stopped where its speed ends" do
    start_the_turns(@aria_token, speed: 4.5)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 3 }
    assert_response :ok
    assert_equal [1, 3, 2], @aria_token.reload.values_at(:column, :row, :movement_spent)

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 7 }
    assert_response :ok
    assert_equal [1, 4, 3], @aria_token.reload.values_at(:column, :row, :movement_spent)
  end

  test "every second diagonal costs 2, from a drop to the next, and nothing is left after the speed" do
    @aria_token.update!(column: 6, row: 5)
    start_the_turns(@aria_token, speed: 4.5)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 7, row: 6 }
    assert_equal [1, true], @aria_token.reload.values_at(:movement_spent, :next_diagonal_doubled)

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 8, row: 7 }
    assert_equal [8, 7, 3, false], @aria_token.reload.values_at(:column, :row, :movement_spent, :next_diagonal_doubled)

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 9, row: 8 }
    assert_response :ok
    assert_equal [8, 7], @aria_token.reload.values_at(:column, :row)
  end

  test "during the turns, the game master moves a player's token without spending its moves" do
    start_the_turns(@aria_token, speed: 4.5)
    sign_in @game_master

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 8, row: 6 }

    assert_equal [8, 6, 0], @aria_token.reload.values_at(:column, :row, :movement_spent)
  end

  test "during the preparation, a player still moves freely" do
    start_the_turns(@aria_token, speed: 4.5)
    @game_table.turn_by_turn.update!(status: :preparing, current_board_token: nil)
    sign_in @player

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 8, row: 6 }

    assert_equal [8, 6, 0], @aria_token.reload.values_at(:column, :row, :movement_spent)
  end

  test "someone not accepted at the table may not move a token" do
    invited = create_user("invite")
    @game_table.participations.create!(user: invited, role: :player, status: :pending)
    sign_in invited

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 2, row: 1 }

    assert_response :not_found
  end

  private

  # The turns running, on the turn of a token; the template names the speed (cells of 1,5 m), Aria walks this far
  def start_the_turns(token, speed:)
    template = @game_table.sheet_template
    template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                             "step" => 0.5, "section" => "Classe" }
    template.character_fields["grid"] = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    template.save!
    @game_table.update!(template_snapshot: template.snapshot)
    @aria.update!(sheet: @aria.sheet.merge("speed" => speed))
    @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
  end

  # A room of 10 × 10, open air down column 5 (walled by the room) but on its last row (the way to the right), the top
  # right closed by open air along row 4, and a cell painted blocked
  def walled_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    (0..8).each { |row| floors["5,#{row}"] = "open_air" }
    (6..9).each { |column| floors["#{column},4"] = "open_air" }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors, "blocked" => ["2,2"])
  end

  def player_character(user, name)
    @game_table.participations.create!(user:, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name:)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
