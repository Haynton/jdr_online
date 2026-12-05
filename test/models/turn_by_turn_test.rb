require "test_helper"

class TurnByTurnTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @tavern = add_map("Taverne")
    BoardMapChanger.new(@game_table, @tavern).call
  end

  test "a table starts its turn by turn in preparation, round 1, without initiative" do
    turn_by_turn = @game_table.create_turn_by_turn!

    assert_predicate turn_by_turn, :preparing?
    assert_equal 1, turn_by_turn.round
    assert_not turn_by_turn.with_initiative
  end

  test "a table has one turn by turn at most" do
    @game_table.create_turn_by_turn!

    assert TurnByTurn.new(game_table: @game_table).tap(&:validate).errors.of_kind?(:game_table_id, :taken)
  end

  test "the round is a whole number from 1, the status one of its two" do
    turn_by_turn = @game_table.build_turn_by_turn(round: 0)

    assert turn_by_turn.tap(&:validate).errors.of_kind?(:round, :greater_than_or_equal_to)
    assert_raises(ArgumentError) { turn_by_turn.status = "paused" }
  end

  test "the current fighter is a token of the board map, never of another map" do
    on_the_board = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1)
    elsewhere = add_map("Cave").board_tokens.create!(character: @wolf, column: 1, row: 1)

    assert @game_table.build_turn_by_turn(current_board_token: on_the_board).valid?
    assert @game_table.build_turn_by_turn(current_board_token: elsewhere).tap(&:validate)
                      .errors.of_kind?(:current_board_token, :not_on_the_board)
  end

  test "the current token taken away leaves no current fighter, the table deleted takes its turn by turn" do
    token = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1)
    turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: token)

    token.destroy!
    assert_nil turn_by_turn.reload.current_board_token

    @game_table.destroy!
    assert_not TurnByTurn.exists?(turn_by_turn.id)
  end

  test "the fighter whose turn starts has spent nothing yet, its next diagonal back to 1" do
    first = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1)
    second = @tavern.board_tokens.create!(character: creature_like(@wolf), column: 2, row: 1,
                                          movement_spent: 4, next_diagonal_doubled: true)
    turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: first)
    first.update!(movement_spent: 3)

    turn_by_turn.update!(current_board_token: second)

    assert_equal [0, false], second.reload.values_at(:movement_spent, :next_diagonal_doubled)
    assert_equal 3, first.reload.movement_spent
  end

  test "a fighter alone in the order starts a new turn at each round" do
    token = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1)
    turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
    token.update!(movement_spent: 5, next_diagonal_doubled: true)

    turn_by_turn.update!(round: 2)

    assert_equal [0, false], token.reload.values_at(:movement_spent, :next_diagonal_doubled)
  end

  test "the end of the turn by turn leaves every token with nothing spent" do
    token = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1)
    turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: token)
    token.update!(movement_spent: 5, next_diagonal_doubled: true)

    turn_by_turn.destroy!

    assert_equal [0, false], token.reload.values_at(:movement_spent, :next_diagonal_doubled)
  end

  test "the cells spent are a whole number from 0" do
    token = @tavern.board_tokens.build(character: @wolf, column: 1, row: 1, movement_spent: -1)

    assert token.tap(&:validate).errors.of_kind?(:movement_spent, :greater_than_or_equal_to)
  end

  test "a token keeps its initiative and its place in the order, whole numbers" do
    token = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1, initiative: 14, turn_position: 0)

    assert_equal [14, 0], token.values_at(:initiative, :turn_position)
    token.turn_position = -1
    assert token.tap(&:validate).errors.of_kind?(:turn_position, :greater_than_or_equal_to)
  end

  private

  def add_map(name)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @game_table.game_maps.create!(name:, columns: 10, rows: 10,
                                  layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
  end
end
