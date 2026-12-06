require "test_helper"

class TurnByTurnNextTurnTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @first, @second = 2.times.map do |position|
      tavern.board_tokens.create!(character: creature_like(wolf), column: position, row: 1, hidden: false,
                                  turn_position: position)
    end
    @hidden = tavern.board_tokens.create!(character: creature_like(wolf), column: 5, row: 1, hidden: true)
    @turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: @first)
  end

  test "the next fighter plays, then after the last the first again in the next round, never a token out of it" do
    next_turn
    assert_equal [@second, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]

    next_turn
    assert_equal [@first, 2], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "a second click on the same turn changes nothing" do
    next_turn(from: @first.id)
    next_turn(from: @first.id)

    assert_equal [@second, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "the current token taken away: the first fighter plays, in the same round" do
    @first.destroy!

    next_turn

    assert_equal [@second, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "the last fighter leaving on its turn: the first plays, in the next round" do
    @turn_by_turn.update!(current_board_token: @second)

    TurnByTurns::NextTurn.new(@game_table).pass_over(@second)

    assert_equal [@first, 2], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "the only fighter leaving on its turn: nobody plays, the round stays" do
    @second.update_columns(turn_position: nil)

    TurnByTurns::NextTurn.new(@game_table).pass_over(@first)

    assert_equal [nil, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "a fighter leaving when it is not its turn changes nothing to the turn" do
    TurnByTurns::NextTurn.new(@game_table).pass_over(@second)

    assert_equal [@first, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "only running turns move on" do
    @turn_by_turn.update!(status: :preparing)

    assert_raises(TurnByTurns::NextTurn::NotRunning) { next_turn }
  end

  private

  def next_turn(from: nil)
    TurnByTurns::NextTurn.new(@game_table.reload).call(from:)
  end
end
