require "test_helper"
require "turbo/broadcastable/test_helper"

class TurnByTurnsTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot, manual_dice_rolls: true)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @wolf_token = tavern.board_tokens.create!(character: wolf, column: 1, row: 1, hidden: false)
    @aria = @game_table.participations.find_by(user: @player)
                       .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @aria_token = tavern.board_tokens.create!(character: @aria, column: 2, row: 1, hidden: false)
  end

  test "the game master starts the turn by turn with initiative: the shown creatures roll, the strip comes back alone" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream

    assert_predicate @game_table.reload.turn_by_turn, :preparing?
    assert @wolf_token.reload.initiative
    assert_select "turbo-stream[action=replace][target=game-room-combat-strip] template" do
      assert_select "[data-combat-strip-state-value=preparing][data-combat-strip-fresh-rolls-value=creatures]" \
                    "[data-combat-strip-initiative-sides-value='20']"
      assert_select "[data-strip-part=status]", text: "Préparation · 1 joueur en attente"
      assert_select "[data-initiative-mark][data-final='#{@wolf_token.initiative}']"
    end
  end

  test "« Lancer le tour par tour » asks who fights: the creatures of the board, those shown ticked, a hidden one said" do
    hidden_wolf = @wolf_token.game_map.board_tokens.create!(character: creature_like(@wolf_token.character),
                                                            column: 6, row: 6, hidden: true)
    sign_in @game_master

    get new_game_table_turn_by_turn_path(@game_table)

    assert_select "turbo-frame##{TurnStartsHelper::FRAME} form[action='#{game_table_turn_by_turn_path(@game_table)}']" do
      assert_select "input[type=checkbox][name='creatures[]'][value='#{@wolf_token.id}'][checked]"
      assert_select "input[type=checkbox][name='creatures[]'][value='#{hidden_wolf.id}']:not([checked])"
      assert_select "label", text: /caché/, count: 1
      assert_select "input[type=checkbox][value='#{@aria_token.id}']", count: 0
      assert_select "button[type=submit]", text: "Demander l'initiative"
    end
  end

  test "only the creatures ticked fight; a hidden one ticked takes its place, shown to the players at « Prêt »" do
    hidden_wolf = @wolf_token.game_map.board_tokens.create!(character: creature_like(@wolf_token.character),
                                                            column: 6, row: 6, hidden: true)
    sign_in @game_master

    post game_table_turn_by_turn_path(@game_table),
         params: { with_initiative: "true", creatures: ["", hidden_wolf.id] }, as: :turbo_stream

    assert_nil @wolf_token.reload.turn_position
    assert hidden_wolf.reload.turn_position
    assert_predicate hidden_wolf, :hidden?
    assert @aria_token.reload.turn_position
    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    assert_not hidden_wolf.reload.hidden?
  end

  test "none ticked: the players alone" do
    sign_in @game_master

    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true", creatures: [""] }, as: :turbo_stream

    assert_nil @wolf_token.reload.turn_position
    assert @aria_token.reload.turn_position
  end

  test "a player gets no window « Lancer le tour par tour »" do
    sign_in @player

    get new_game_table_turn_by_turn_path(@game_table)

    assert_response :not_found
  end

  test "starting the turn by turn sends the players their strip, in preparation, without a reload" do
    sign_in @game_master
    player = @game_table.participations.find_by(user: @player)

    broadcasts = capture_turbo_stream_broadcasts([@game_table, player]) do
      post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    end

    strip = broadcasts.find { |broadcast| broadcast["target"] == "game-room-combat-strip" }
    assert_includes strip.to_html, 'data-combat-strip-state-value="preparing"'
  end

  test "during a preparation with initiative, the strip follows the rolls: the highest first, the awaited after" do
    another_wolf = creature_like(@wolf_token.character)
    second_wolf = @wolf_token.game_map.board_tokens.create!(character: another_wolf, column: 5, row: 5, hidden: false)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }
    @wolf_token.update_columns(initiative: 3)
    second_wolf.update_columns(initiative: 18)
    TurnByTurns::Order.new(@game_table).sort_by_rolls

    get game_table_path(@game_table)

    keys = css_select("ol[data-action~='pointerdown->combat-strip#pointerDown']:not([data-whole-order]) [data-group-key]").map { |portrait| portrait["data-group-key"] }
    assert_equal ["token-#{second_wolf.id}", "token-#{@wolf_token.id}", "character-#{@aria.id}"], keys
  end

  test "without JavaScript, the room is loaded again, without the shuffle" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }

    assert_redirected_to game_table_path(@game_table)
    follow_redirect!
    assert_select "[data-combat-strip-state-value=preparing][data-combat-strip-fresh-rolls-value='']"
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

  test "a second click at the same moment finds the turn by turn started meanwhile: no error, the strip comes back" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    first = @game_table.reload.turn_by_turn

    while_the_check_sees_no_turn_by_turn do
      post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream
    end

    assert_response :ok
    assert_equal first, @game_table.reload.turn_by_turn
    assert_select "[data-combat-strip-state-value=preparing] [data-strip-part=status]", text: "Préparation"
  end

  test "the game master ends the turn by turn: the order and the initiatives are cleared" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }

    players_strips = capture_turbo_stream_broadcasts([@game_table, @aria.participation]) do
      delete game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    end

    assert_select "turbo-stream[target=game-room-combat-strip] [data-combat-strip-state-value='']"
    assert_nil @game_table.reload.turn_by_turn
    assert_equal [nil, nil], @wolf_token.reload.values_at(:initiative, :turn_position)
    players_strip = players_strips.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert players_strip.at_css("#game-room-story-card"), "the players go back to their card of the narration"
  end

  test "the game master saves the order by hand; a wrong list is refused; a player never" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream

    player = @game_table.participations.find_by(user: @player)
    assert_turbo_stream_broadcasts([@game_table, player]) do
      patch game_table_turn_order_path(@game_table), params: { token_ids: [@wolf_token.id, @aria_token.id] }
    end
    assert_response :no_content
    assert_equal [0, 1], [@wolf_token.reload.turn_position, @aria_token.reload.turn_position]

    patch game_table_turn_order_path(@game_table), params: { token_ids: [@wolf_token.id] }
    assert_response :unprocessable_content

    sign_in @player
    patch game_table_turn_order_path(@game_table), params: { token_ids: [@aria_token.id, @wolf_token.id] }
    assert_response :not_found
    assert_equal 0, @wolf_token.reload.turn_position
  end

  test "without initiative, nobody is awaited and there is no button to roll for the players" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream

    assert_select "li[data-awaited]", count: 0
  end

  test "ready: the turns begin, the strip comes back running, the players get theirs on their own stream" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    player = @game_table.participations.find_by(user: @player)

    assert_turbo_stream_broadcasts([@game_table, player]) do
      patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    end

    assert_predicate @game_table.reload.turn_by_turn, :running?
    assert_select "[data-combat-strip-state-value=running] [data-strip-part=round]", text: "Tour 1"
    assert_select "[data-group-key='character-#{@aria.id}'][data-current]"
  end

  test "the strip comes drawn for its state: during the turns, neither the start nor the buttons of the preparation" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    assert_select "[data-strip-part=preparation] button", text: "Prêt"
    assert_select "[data-strip-part=fight]", count: 0

    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream

    assert_select "##{ActionWindowsHelper::DOCK_ID} button", text: "Tour suivant"
    assert_select "[data-strip-part=preparation]", count: 0
    assert_select "button", text: "Lancer le tour par tour", count: 0
  end

  test "ready rolls for the players still awaited: the game master sees their rolls, on every tab" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream

    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    end

    assert_select "[data-combat-strip-fresh-rolls-value='character-#{@aria.id}']"
    assert(strips.any? { |stream| stream.at_css("[data-combat-strip-state-value=running]") }, "the other tabs follow")
  end

  test "once the turns run, a player sees the creatures shown and whose turn it is, never the rolls" do
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream
    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream

    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-combat-strip [data-side=enemy]:not([hidden])", count: 1
    assert_select "#game-room-combat-strip [data-current]", count: 1
    assert_select "[data-initiative-mark]", count: 0
  end

  test "next turn: the gold ring moves on, the players get the strip; a hidden token stays out of the fight" do
    another_wolf = creature_like(@wolf_token.character)
    hidden_wolf = @wolf_token.game_map.board_tokens.create!(character: another_wolf, column: 6, row: 6)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    first = @game_table.reload.turn_by_turn.current_board_token
    player = @game_table.participations.find_by(user: @player)

    assert_turbo_stream_broadcasts([@game_table, player]) do
      assert_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        post game_table_next_turn_path(@game_table), params: { from: first.id }, as: :turbo_stream
      end
    end

    assert_not_equal first, @game_table.reload.turn_by_turn.current_board_token
    assert_select "button[aria-controls=game-room-out-of-fight][aria-label='Hors combat : 1 combattant']"
    assert_select "#game-room-out-of-fight[hidden]" do
      assert_select "button[data-window-url='#{edit_game_table_npc_path(@game_table, another_wolf, place: "token-#{hidden_wolf.id}")}']" \
                    "[data-action~='combat-strip#openWindow']", text: /Loup/
      assert_select "form[action='#{game_table_board_token_path(@game_table, hidden_wolf)}']" do
        assert_select "input[name=hidden][value=false]"
        assert_select "button", text: "Ajouter"
      end
    end
    assert_select "li[data-token-id='#{hidden_wolf.id}']", count: 0
  end

  test "a reinforcement shown by the game master during the turns joins the order, the strips go to everyone" do
    another_wolf = creature_like(@wolf_token.character)
    hidden_wolf = @wolf_token.game_map.board_tokens.create!(character: another_wolf, column: 6, row: 6)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream
    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    player = @game_table.participations.find_by(user: @player)

    assert_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      assert_turbo_stream_broadcasts([@game_table, player]) do
        patch game_table_board_token_path(@game_table, hidden_wolf), params: { hidden: "false" }, as: :turbo_stream
      end
    end

    assert hidden_wolf.reload.turn_position
    assert hidden_wolf.initiative
    assert_not hidden_wolf.hidden?
  end

  test "once the turns run, the game master gets the roll of a reinforcement alone, to show it a moment" do
    another_wolf = creature_like(@wolf_token.character)
    hidden_wolf = @wolf_token.game_map.board_tokens.create!(character: another_wolf, column: 6, row: 6)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }, as: :turbo_stream
    patch game_table_turn_by_turn_path(@game_table), as: :turbo_stream

    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_board_token_path(@game_table, hidden_wolf), params: { hidden: "false" }, as: :turbo_stream
    end
    strip = strips.find { |stream| stream["target"] == "game-room-combat-strip" }

    marks = strip.css("[data-initiative-mark]")
    assert_equal [hidden_wolf.reload.initiative.to_s], marks.map { |mark| mark["data-final"] }
    fresh_rolls = strip.at_css("[data-combat-strip-fresh-rolls-value]")["data-combat-strip-fresh-rolls-value"]
    assert_equal "token-#{hidden_wolf.id}", fresh_rolls
  end

  test "a player put during the turns rolls in their window, the game master sees their roll" do
    @aria_token.update_columns(hidden: true)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
    TurnByTurns::Ready.new(@game_table.reload).call
    sign_in @game_master
    participation = @aria.participation

    own_stream = capture_turbo_stream_broadcasts([@game_table, participation]) do
      patch game_table_board_token_path(@game_table, @aria_token), params: { hidden: false }
    end
    assert(own_stream.any? { |stream| stream["target"] == GameRoomInitiativeHelper::INITIATIVE_PROMPT_ID })

    sign_in @player
    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      post game_table_player_initiative_path(@game_table), params: { player_initiative: { typed_die: 15 } },
                                                           as: :turbo_stream
    end
    strip = strips.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert_equal "character-#{@aria.id}",
                 strip.at_css("[data-combat-strip-fresh-rolls-value]")["data-combat-strip-fresh-rolls-value"]
  end

  test "« Tour suivant » rolls for a player put during the turns who has not rolled yet, then moves on" do
    @aria_token.update_columns(hidden: true)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative: true).call
    TurnByTurns::Ready.new(@game_table.reload).call
    sign_in @game_master
    patch game_table_board_token_path(@game_table, @aria_token), params: { hidden: false }

    get game_table_path(@game_table)
    assert_select "[data-strip-part=fight] button[disabled]", count: 0
    post game_table_next_turn_path(@game_table), params: { from: @wolf_token.id }, as: :turbo_stream

    assert @aria_token.reload.initiative
    assert_equal "initiative_rolled", @game_table.chat_messages.last.event_key
    assert_select "[data-combat-strip-fresh-rolls-value='character-#{@aria.id}']"
    assert_equal @aria_token, @game_table.turn_by_turn.reload.current_board_token
  end

  test "a strip with nobody keeps its place out of the turns, and its buttons while a turn by turn goes on" do
    @aria.participation.destroy!
    @wolf_token.destroy!
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-combat-strip[hidden]"

    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream

    strip = "turbo-stream[target=game-room-combat-strip] template [data-combat-strip-state-value=preparing]"
    assert_select "#{strip} form[action='#{game_table_turn_by_turn_path(@game_table)}']"
  end

  test "a token shown during the preparation is shown to the players when the game master cancels it" do
    @wolf_token.update_columns(hidden: true)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    patch game_table_board_token_path(@game_table, @wolf_token), params: { hidden: false }
    assert_predicate @wolf_token.reload, :hidden?

    players_board = capture_turbo_stream_broadcasts(@game_table) do
      delete game_table_turn_by_turn_path(@game_table), as: :turbo_stream
    end

    assert_nil @game_table.reload.turn_by_turn
    assert_not @wolf_token.reload.hidden?
    assert(players_board.any? { |stream| stream["target"] == BoardTokensSender::PLAYER_TOKENS_ID })
  end

  test "a token shown during the preparation looks shown on the game master's board, and he may hide it again" do
    @wolf_token.update_columns(hidden: true)
    sign_in @game_master
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "false" }, as: :turbo_stream
    patch game_table_board_token_path(@game_table, @wolf_token), params: { hidden: false }

    get game_table_path(@game_table)
    wolf_on_the_board = JSON.parse(css_select("[data-room-board-target=tokens]").first["data-tokens"])
                            .find { |token| token["id"] == @wolf_token.id }
    assert_equal false, wolf_on_the_board["hidden"], "its menu offers to hide it"

    patch game_table_board_token_path(@game_table, @wolf_token), params: { hidden: true }
    assert_equal [true, nil], @wolf_token.reload.values_at(:hidden, :turn_position)
  end

  test "a player neither starts nor ends a turn by turn" do
    sign_in @player
    post game_table_turn_by_turn_path(@game_table), params: { with_initiative: "true" }
    assert_response :not_found

    sign_in @player
    delete game_table_turn_by_turn_path(@game_table)
    assert_response :not_found
    assert_nil @game_table.reload.turn_by_turn

    sign_in @player
    patch game_table_turn_by_turn_path(@game_table)
    assert_response :not_found

    sign_in @player
    post game_table_next_turn_path(@game_table)
    assert_response :not_found
  end

  private

  # Two requests at the same moment: the second checked before the first saved, the index of the database refuses it
  def while_the_check_sees_no_turn_by_turn
    check = TurnByTurn.validators_on(:game_table_id).grep(ActiveRecord::Validations::UniquenessValidator).sole
    check.define_singleton_method(:validate_each) { |*| nil }
    yield
  ensure
    check.singleton_class.remove_method(:validate_each)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
