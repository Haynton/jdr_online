require "test_helper"

class TurnByTurnStarterTest < ActiveSupport::TestCase
  INITIATIVE = { "label" => "Initiative", "sides" => 20, "modifier_from" => "intelligence" }.freeze

  class DieOfFifteen
    def rand(_range)
      15
    end
  end

  setup do
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["dice_rolls"] = { "initiative" => INITIATIVE }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    @aria = @game_table.participations.create!(user: player, role: :player)
                       .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                          sheet: { "intelligence" => 14 })
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: open_layout)
    BoardMapChanger.new(@game_table, @tavern).call
  end

  test "with initiative, every shown creature rolls at once, the players wait for their own roll" do
    first_wolf = put(@wolf, 1, hidden: false)
    second_wolf = put(creature_like(@wolf), 2, hidden: false)
    aria_token = put(@aria, 3, hidden: false)

    turn_by_turn = start(with_initiative: true)

    assert_predicate turn_by_turn, :preparing?
    assert turn_by_turn.with_initiative
    assert_equal [15, 15, nil], [first_wolf, second_wolf, aria_token].map { |token| token.reload.initiative }
  end

  test "a token hidden from the players neither rolls nor takes a place" do
    hidden_wolf = put(@wolf, 1, hidden: true)

    start(with_initiative: true)

    assert_equal [nil, nil], hidden_wolf.reload.values_at(:initiative, :turn_position)
  end

  test "the places follow the strip: the players first, then the creatures by name and in the order they were put" do
    tokens = [put(@wolf, 5, hidden: false), put(@aria, 6, hidden: false),
              put(creature_like(@wolf), 4, hidden: false)]

    start(with_initiative: false)

    assert_equal [1, 0, 2], tokens.map { |token| token.reload.turn_position }
  end

  test "without initiative, or with a template that has no initiative, nobody rolls" do
    wolf_token = put(@wolf, 1, hidden: false)
    @game_table.sheet_template.character_fields.delete("dice_rolls")
    @game_table.sheet_template.save!
    @game_table.update!(template_snapshot: @game_table.sheet_template.snapshot)

    turn_by_turn = start(with_initiative: true)

    assert_not turn_by_turn.with_initiative
    assert_nil wolf_token.reload.initiative
  end

  test "an initiative and a place left by an earlier turn by turn are cleared" do
    hidden_wolf = put(@wolf, 1, hidden: true)
    hidden_wolf.update_columns(initiative: 12, turn_position: 3)

    start(with_initiative: true)

    assert_equal [nil, nil], hidden_wolf.reload.values_at(:initiative, :turn_position)
  end

  test "without a map on the board, the turn by turn starts with nobody placed" do
    @game_table.update!(board_game_map: nil)

    assert_predicate start(with_initiative: true), :persisted?
  end

  test "a table already in turn by turn does not start a second one" do
    start(with_initiative: false)

    assert_raises(ActiveRecord::RecordInvalid) { start(with_initiative: false) }
  end

  private

  def start(with_initiative:)
    TurnByTurns::Starter.new(@game_table.reload, with_initiative:, random: DieOfFifteen.new).call
  end

  def put(character, column, hidden:)
    @tavern.board_tokens.create!(character:, column:, row: 1, hidden:)
  end

  def open_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end
end
