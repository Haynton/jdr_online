require "test_helper"

class TurnByTurnOrderTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    @first, @second, @third, @fourth = 4.times.map do |position|
      tavern.board_tokens.create!(character: creature_like(wolf), column: position, row: 1, turn_position: position)
    end
    @order = TurnByTurns::Order.new(@game_table)
  end

  test "sorted by the rolls: the highest first, those without a roll after, in the order they had" do
    @first.update_columns(initiative: 4)
    @third.update_columns(initiative: 15)

    @order.sort_by_rolls

    assert_equal [@third, @first, @second, @fourth], @order.fighters.to_a
  end

  test "a roll arriving later slips before the first lower roll, the others keep the order of the game master" do
    @first.update_columns(initiative: 3)
    @second.update_columns(initiative: 18)
    @fourth.update_columns(initiative: 10)

    @order.place_by_roll(@fourth)

    assert_equal [@fourth, @first, @second, @third], @order.fighters.to_a
  end

  test "the game master orders the fighters by hand, all of them and nothing else" do
    @order.reorder([@third, @first, @fourth, @second].map(&:id))
    assert_equal [@third, @first, @fourth, @second], @order.fighters.to_a

    assert_raises(TurnByTurns::Order::InvalidOrder) { @order.reorder([@first.id, @second.id]) }
    assert_raises(TurnByTurns::Order::InvalidOrder) { @order.reorder([@first, @second, @third, @fourth].map(&:id) + [0]) }
  end
end
