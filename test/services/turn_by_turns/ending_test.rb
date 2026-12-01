require "test_helper"

# A turn by turn ended by another request at the same moment (a double click on « Fin du tour par tour », « Annuler »
# while another map is put on the board): the second one finds nothing left to do, without an error
class TurnByTurnEndingTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @wolf = tavern.board_tokens.create!(character: @game_table.characters.create!(kind: :monster, name: "Loup"),
                                        column: 1, row: 1, hidden: false, turn_position: 0)
    @game_table.create_turn_by_turn!(status: :running, current_board_token: @wolf)
    @second_request_table = GameTable.find(@game_table.id).tap(&:turn_by_turn)
  end

  test "ending a turn by turn already ended elsewhere gives nothing to show, without an error" do
    TurnByTurns::Ending.new(@game_table).call

    assert_equal [], TurnByTurns::Ending.new(@second_request_table).call
    assert_nil @second_request_table.turn_by_turn
  end

  test "passing the turn of a fighter when the turn by turn ended elsewhere does nothing, without an error" do
    TurnByTurns::Ending.new(@game_table).call

    assert_nothing_raised { TurnByTurns::NextTurn.new(@second_request_table).pass_over(@wolf) }
  end

  test "« Tour suivant » when the turn by turn ended elsewhere: not running, which the strip answers" do
    TurnByTurns::Ending.new(@game_table).call

    assert_raises(TurnByTurns::NextTurn::NotRunning) { TurnByTurns::NextTurn.new(@second_request_table).call }
  end

  test "« Prêt » when the preparation was cancelled elsewhere: not preparing, which the strip answers" do
    @game_table.turn_by_turn.update!(status: :preparing)
    @second_request_table.turn_by_turn.reload
    TurnByTurns::Ending.new(@game_table).call

    assert_raises(TurnByTurns::Ready::NotPreparing) { TurnByTurns::Ready.new(@second_request_table).call }
  end
end
