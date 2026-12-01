require "test_helper"

class TurnByTurnReadyTest < ActiveSupport::TestCase
  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  class DieOfTwo
    def rand(_range)
      2
    end
  end

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    aria = @game_table.participations.create!(user: player, role: :player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @aria_token = tavern.board_tokens.create!(character: aria, column: 1, row: 1, hidden: false)
    @wolf_token = tavern.board_tokens.create!(character: @game_table.characters.create!(kind: :monster, name: "Loup"),
                                              column: 2, row: 1, hidden: false)
  end

  test "ready: the players who have not rolled are rolled for, the turns begin at round 1 with the first fighter" do
    TurnByTurns::Starter.new(@game_table, with_initiative: true).call
    @wolf_token.update_columns(initiative: 9)
    TurnByTurns::Order.new(@game_table).sort_by_rolls

    TurnByTurns::Ready.new(@game_table.reload, random: DieOfTwo.new).call
    turn_by_turn = @game_table.turn_by_turn.reload

    assert_predicate turn_by_turn, :running?
    assert_equal 1, turn_by_turn.round
    assert @aria_token.reload.initiative
    assert_equal @wolf_token, turn_by_turn.current_board_token
  end

  test "without initiative, nobody rolls: the first of the order plays first" do
    TurnByTurns::Starter.new(@game_table, with_initiative: false).call

    TurnByTurns::Ready.new(@game_table.reload).call

    assert_nil @aria_token.reload.initiative
    assert_equal @aria_token, @game_table.turn_by_turn.reload.current_board_token
  end

  test "only a turn by turn in preparation gets ready" do
    assert_raises(TurnByTurns::Ready::NotPreparing) { TurnByTurns::Ready.new(@game_table).call }

    TurnByTurns::Starter.new(@game_table, with_initiative: false).call
    TurnByTurns::Ready.new(@game_table.reload).call
    assert_raises(TurnByTurns::Ready::NotPreparing) { TurnByTurns::Ready.new(@game_table.reload).call }
  end
end
