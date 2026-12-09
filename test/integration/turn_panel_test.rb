require "test_helper"
require "turbo/broadcastable/test_helper"

# The panel of the turn of a player (game_rooms/_turn_panel, decisions of 3 December): above the strip of the fighters,
# only on the turn of their character or of one of its companions, with what is left of its moves; nothing otherwise
class TurnPanelTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  GRID = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed", "npc_speed_from" => "speed" }.freeze
  TURN_ACTIONS = [{ "key" => "action", "label" => "Action" }, { "key" => "reaction", "label" => "Réaction" }].freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @sheet_template.character_fields["fields"] << { "key" => "speed", "label" => "Vitesse (m)", "type" => "number",
                                                    "step" => 0.5, "section" => "Classe" }
    @sheet_template.character_fields["grid"] = GRID
    @sheet_template.character_fields["turn_actions"] = TURN_ACTIONS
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

    assert_select "#game-room-combat-strip #game-room-player-turn-card[data-player-turn-card=playing]" do
      assert_select "#turn-card-walk-#{@aria_token.id}[data-remaining-cells='6'][data-next-diagonal-doubled=false]" \
                    "[title=?]", "Déplacement : 9 m sur 9 m", text: /9 m/
      assert_select "button", text: "Finir mon tour"
    end
    assert_select "#game-room-combat-strip [data-current]", count: 1
    assert_select "#game-room-combat-strip ol [data-current][data-group-key]", count: 1
  end

  test "on the turn of a companion, its own speed, under its name" do
    start_the_turns(@wolf_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-turn-panel h3", text: "Tour de Loup"
    assert_select "#turn-movement-#{@wolf_token.id}", text: /12 m sur 12 m/
  end

  test "no panel on the turn of another, during the preparation, nor for the game master" do
    start_the_turns(@goblin_token)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0
    # Their own card stays in the middle (decision of Anthony, 4 December); the goblin is ringed in the strip
    assert_select "#game-room-player-turn-card[data-player-turn-card=waiting]:not([data-current])", text: /Aria/
    assert_select "#game-room-turn-card", count: 0
    assert_select "#game-room-combat-strip [data-current][title=Gobelin]"
    # No round pill: the card says who plays, the round is the game master's
    assert_select "[data-spec=round]", count: 0

    @game_table.turn_by_turn.update!(status: :preparing, current_board_token: nil)
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0

    @game_table.turn_by_turn.update!(status: :running, current_board_token: @aria_token)
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-turn-panel", count: 0
  end

  test "when the template names no speed, the panel still has « Fin de tour », without moves to count" do
    @sheet_template.character_fields["grid"] = GRID.except("speed_from")
    @sheet_template.save!
    start_the_turns(@aria_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-player-turn-card" do
      assert_select "button", text: "Finir mon tour"
    end
    assert_select "#turn-card-walk-#{@aria_token.id}", count: 0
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

  test "the game master's card while a player plays: « Demander un jet », « Tour suivant », no « Faire réagir »" do
    start_the_turns(@aria_token)
    sign_in @game_master

    get game_table_path(@game_table)

    # « Faire réagir » waits for a creature whose reach the player leaves (creature_reach_left_test.rb); « Demander un
    # jet » (of this player alone) and « Tour suivant »
    assert_select "##{ActionWindowsHelper::DOCK_ID}" do
      assert_select "button[aria-controls=#{ActionWindowsHelper::DIALOG_ID}]", count: 0
      assert_select "button[data-roll-request-opener][data-participation-id=?]",
                    @aria_token.character.participation.id.to_s, text: "Demander un jet"
      assert_select "button", text: "Tour suivant"
    end
    assert_select "section[data-turn-sheet]", count: 0
    assert_select "#game-room-turn-panel", count: 0
    assert_select "button[data-strip-part=status]", text: "Fin du tour par tour"
    assert_select "[data-strip-part=dock]", count: 0
  end

  test "the window of the actions of the player who plays: what is left of their moves, their sheet, no attack" do
    start_the_turns(@aria_token)
    sign_in @game_master

    get game_table_board_token_action_window_path(@game_table, @aria_token)

    assert_select "turbo-frame##{ActionWindowsHelper::FRAME}" do
      assert_select "h2", text: /#{@aria_token.character.name}/
      assert_select "#turn-movement-#{@aria_token.id}[title='Déplacement : 9 m sur 9 m']", text: /9 m/
      # Its portrait opens the window of the character; its actions are played by its player
      assert_select "a[data-turbo-frame=?][href=?]", GameRoomHelper::SHEET_FRAME,
                    game_table_character_sheet_path(@game_table, @aria_token.character), count: 1
      assert_select "p", text: "Ses actions sont jouées par son joueur."
      assert_select "#action-window-verbs-#{@aria_token.id}", count: 0
    end
  end

  test "the window of the actions: the game master alone, a token of the fight" do
    start_the_turns(@aria_token)

    sign_in @player
    get game_table_board_token_action_window_path(@game_table, @goblin_token)
    assert_response :not_found

    sign_in @game_master
    get game_table_board_token_action_window_path(@game_table, @goblin_token)
    assert_select "h2", text: /Gobelin/
  end

  test "in the game master's window, « +N » of the states opens the window of the creature, as its portrait does" do
    conditions = %w[blinded prone poisoned stunned].map { |key| { "key" => key, "label" => key.capitalize } }
    @game_table.update!(template_snapshot: @game_table.template_snapshot.deep_merge(
      "character_fields" => { "conditions" => conditions }
    ))
    @goblin_token.character.update!(conditions: conditions.pluck("key"))
    start_the_turns(@goblin_token)
    sign_in @game_master

    get game_table_board_token_action_window_path(@game_table, @goblin_token)

    sheet = edit_game_table_npc_path(@game_table, @goblin_token.character,
                                     place: CombatStrip.place_key(@goblin_token.character, @goblin_token))
    assert_select "a[data-spec='turn-card.states-more'][href=?][data-turbo-frame=?]", sheet,
                  GameTables::NpcDialogHelper::NPC_FRAME, text: "+1"
  end

  test "on the turn of a creature with a speed, the game master sees its moves in its window" do
    @goblin_token.character.update!(sheet: { "speed" => 6 })
    start_the_turns(@goblin_token)
    sign_in @game_master

    get game_table_path(@game_table)
    # No button to open its card, which opens by itself
    assert_select "button[aria-controls=#{ActionWindowsHelper::DIALOG_ID}]", count: 0
    # On an enemy's turn, the whole table (its targets' saving throws)
    assert_select "#game-room-combat-strip [data-roll-request-opener]:not([data-participation-id])", count: 1

    get game_table_board_token_action_window_path(@game_table, @goblin_token)
    assert_select "#turn-movement-#{@goblin_token.id}[title='Déplacement : 6 m sur 6 m']", text: /6 m/
  end

  test "the game master's drops spend his creature's moves on its turn, never stopped by them" do
    @goblin_token.character.update!(sheet: { "speed" => 6 })
    start_the_turns(@goblin_token)
    sign_in @game_master

    sent = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      patch game_table_board_token_move_path(@game_table, @goblin_token), params: { column: 8, row: 5 }
    end
    assert_includes sent.find { |stream| stream["target"] == "turn-movement-#{@goblin_token.id}" }.to_html,
                    "1,5 m sur 6 m"

    patch game_table_board_token_move_path(@game_table, @goblin_token), params: { column: 8, row: 0 }

    assert_response :success
    assert_equal [8, 0], [@goblin_token.reload.column, @goblin_token.row]
    assert_equal 0, @goblin_token.remaining_cells
  end

  test "the game master moving a player's token on its turn spends none of its moves" do
    start_the_turns(@aria_token)
    sign_in @game_master

    patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 5 }

    assert_equal 0, @aria_token.reload.movement_spent
  end

  test "on the turn of a creature without a speed, the game master has its window, without moves to count" do
    start_the_turns(@goblin_token)
    sign_in @game_master

    get game_table_board_token_action_window_path(@game_table, @goblin_token)

    assert_select "h2", text: /#{@goblin_token.numbered_name}/
    assert_select "[id^=turn-movement-]", count: 0
  end

  test "a player's drop on its turn tells the game master alone what is left of its moves" do
    start_the_turns(@aria_token)
    sign_in @player

    game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      players_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
        patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 3 }
      end
      assert_not players_broadcasts.any? { |stream| stream["target"] == "turn-movement-#{@aria_token.id}" }
    end

    sent = game_master_broadcasts.find { |stream| stream["target"] == "turn-movement-#{@aria_token.id}" }
    assert_includes sent.to_html, "6 m sur 9 m"
  end

  test "on their turn, a player marks an action used; it is used once, and the game master sees it" do
    start_the_turns(@aria_token)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-player-turn-card [data-turn-left] form[method=post] button", text: "Action"

    game_master_broadcasts = nil
    players_broadcasts = capture_turbo_stream_broadcasts([@game_table, @aria_token.character.participation]) do
      game_master_broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
        post game_table_board_token_turn_actions_path(@game_table, @aria_token, key: "action"), as: :turbo_stream
      end
    end

    assert_response :ok
    assert_equal ["action"], @aria_token.reload.turn_actions_spent
    card = players_broadcasts.find { |stream| stream["target"] == PlayerTurnCardsHelper::CARD_ID }
    assert_equal "morph", card["method"]
    assert card.at_css("span[title='Action, utilisée']"), "the action played is spent on the card"
    assert card.at_css("form button", text: "Réaction")
    sent = game_master_broadcasts.find { |stream| stream["target"] == "turn-actions-#{@aria_token.id}" }
    assert sent.at_css("form input[name=_method][value=delete]"), "the game master may give it back"

    post game_table_board_token_turn_actions_path(@game_table, @aria_token, key: "action"), as: :turbo_stream
    assert_response :unprocessable_content
    post game_table_board_token_turn_actions_path(@game_table, @aria_token, key: "spell"), as: :turbo_stream
    assert_response :unprocessable_content
  end

  test "never out of its turn, nor on a token the player does not move" do
    start_the_turns(@goblin_token)
    sign_in @player

    post game_table_board_token_turn_actions_path(@game_table, @aria_token, key: "action"), as: :turbo_stream
    assert_response :unprocessable_content
    post game_table_board_token_turn_actions_path(@game_table, @goblin_token, key: "action"), as: :turbo_stream
    assert_response :not_found
    assert_empty @aria_token.reload.turn_actions_spent
  end

  test "the game master alone gives an action back, and the player sees it" do
    start_the_turns(@aria_token)
    @aria_token.update!(turn_actions_spent: ["reaction"])

    sign_in @player
    delete game_table_board_token_turn_action_path(@game_table, @aria_token, "reaction"), as: :turbo_stream
    assert_response :not_found

    sign_in @game_master
    players_broadcasts = capture_turbo_stream_broadcasts([@game_table, @aria_token.character.participation]) do
      delete game_table_board_token_turn_action_path(@game_table, @aria_token, "reaction"), as: :turbo_stream
    end

    assert_empty @aria_token.reload.turn_actions_spent
    card = players_broadcasts.find { |stream| stream["target"] == PlayerTurnCardsHelper::CARD_ID }
    assert_equal 2, card.css("[data-spec='turn-card.reserves'] form[method=post]").size
  end

  test "its actions come back when its turn starts again" do
    start_the_turns(@aria_token)
    @aria_token.update!(turn_actions_spent: %w[action reaction])

    @game_table.turn_by_turn.update!(round: 2)

    assert_empty @aria_token.reload.turn_actions_spent
  end

  test "a template without actions of a turn shows none" do
    @sheet_template.character_fields.delete("turn_actions")
    @sheet_template.save!
    @game_table.update!(template_snapshot: @sheet_template.snapshot)
    start_the_turns(@aria_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-player-turn-card[data-player-turn-card=playing]"
    assert_select "[data-spec='turn-card.reserves'] form", count: 0
  end

  test "the turn card goes to its player alone, by morphing, with what a drop left of its moves" do
    start_the_turns(@aria_token)
    sign_in @player

    table_broadcasts = nil
    players_broadcasts = capture_turbo_stream_broadcasts([@game_table, @aria_token.character.participation]) do
      table_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
        patch game_table_board_token_move_path(@game_table, @aria_token), params: { column: 1, row: 3 }
      end
    end

    card = players_broadcasts.find { |stream| stream["target"] == PlayerTurnCardsHelper::CARD_ID }
    assert_equal "morph", card["method"]
    assert card.at_css("#turn-card-walk-#{@aria_token.id}[data-remaining-cells='4']"), "6 m of 9 m left"
    assert_not table_broadcasts.any? { |stream| stream["target"] == PlayerTurnCardsHelper::CARD_ID }
  end

  test "no turn card is sent while the card of a companion is in the middle, nor out of the turns" do
    start_the_turns(@wolf_token)

    broadcasts = capture_turbo_stream_broadcasts([@game_table, @aria_token.character.participation]) do
      TurnByTurns::TurnCardSender.to_player_of(@aria_token.character)
      @game_table.turn_by_turn.update!(status: :preparing, current_board_token: nil)
      TurnByTurns::TurnCardSender.to_player_of(@aria_token.character)
    end

    assert_empty broadcasts
  end

  test "while another plays, the turn card says who plays and greys nothing it has not" do
    start_the_turns(@goblin_token)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-player-turn-card[data-player-turn-card=waiting]" do
      assert_select "[data-spec='turn-card.who-plays']", text: "Gobelin joue"
      assert_select "[data-spec='turn-card.states-empty']", text: "Aucun état"
      assert_select "form[action='#{game_table_turn_end_path(@game_table)}']", count: 0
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

  # Every token in the order, as « Prêt » leaves them (TurnByTurns::Ready)
  def start_the_turns(token)
    [@aria_token, @wolf_token, @goblin_token].each_with_index do |placed, position|
      placed.update!(turn_position: position)
    end
    @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
