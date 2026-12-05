require "test_helper"
require "turbo/broadcastable/test_helper"

# Tokens of a turn by turn deleted without being taken away one by one: with their character, by a smaller grid, or
# with their map taken off the board. They leave the order first (the turn passes on), and every strip follows
class TurnByTurnFightersGoneTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 12, rows: 12, layout: layout(size: 12))
    BoardMapChanger.new(@game_table, @tavern).call
    @first = @tavern.board_tokens.create!(character: @wolf, column: 1, row: 1, hidden: false, turn_position: 0)
    @second = @tavern.board_tokens.create!(character: @goblin, column: 11, row: 11, hidden: false, turn_position: 1)
    @third = @tavern.board_tokens.create!(character: creature_like(@wolf), column: 2, row: 1, hidden: false,
                                          turn_position: 2)
    @turn_by_turn = @game_table.create_turn_by_turn!(status: :running, current_board_token: @second)
  end

  test "an enemy deleted on its turn: the turn passes to the next fighter, the strips follow" do
    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      @goblin.destroy!
    end

    assert_equal [@third, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
    assert_equal [@first, @third], fighters
    assert(strips.any? { |stream| stream["target"] == "game-room-combat-strip" })
  end

  test "every fighter leaving at once, the one whose turn it is listed first: nobody plays, the round stays" do
    @turn_by_turn.update!(current_board_token: @third)

    TurnByTurns::Visibility.leave_all([@third, @first, @second])

    assert_equal [nil, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "some fighters leaving at once with the one whose turn it is: the turn passes once, to one who stays" do
    TurnByTurns::Visibility.leave_all([@second, @first])

    assert_equal [@third, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
  end

  test "a grid made smaller: the fighters left outside leave the order, the turn passes on" do
    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      @tavern.update!(columns: 10, rows: 10, layout:)
    end
    strip = strips.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert strip.at_css("[data-group-key='token-#{@third.id}'][data-current]"), "the strip rings the one who plays now"

    assert_not BoardToken.exists?(@second.id)
    assert_equal [@third, 1], [@turn_by_turn.reload.current_board_token, @turn_by_turn.round]
    assert_equal [@first, @third], fighters
  end

  test "another map on the board ends the turn by turn" do
    crypt = @game_table.game_maps.create!(name: "Crypte", columns: 10, rows: 10, layout: layout)
    crypt.board_tokens.create!(character: @wolf, column: 3, row: 3, hidden: false)

    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      BoardMapChanger.new(@game_table, crypt).call
    end

    assert_nil @game_table.reload.turn_by_turn
    assert_nil @first.reload.turn_position
    strip = strips.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert strip.at_css("[data-combat-strip-state-value='']"), "the strip leaves the fight"
  end

  test "the map of the board deleted ends the turn by turn, and every strip leaves the fight" do
    strips = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      @tavern.destroy!
    end

    assert_nil @game_table.reload.turn_by_turn
    assert(strips.any? { |stream| stream["target"] == "game-room-combat-strip" })
  end

  test "the same map sent again keeps the turn by turn" do
    BoardMapChanger.new(@game_table, @tavern).call

    assert_equal @second, @game_table.reload.turn_by_turn.current_board_token
  end

  private

  def layout(size: 10)
    floors = (0...size).to_a.product((0...size).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def fighters
    TurnByTurns::Order.new(@game_table.reload).fighters.to_a
  end
end
