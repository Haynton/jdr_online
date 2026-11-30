require "test_helper"

class OneOfAKindTokensTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "unique@example.com", username: "uniquekeeper", password: TEST_PASSWORD)
    hit_points = { "key" => "hp", "label" => "PV", "type" => "resource" }
    sheet_template = SheetTemplate.create!(name: "Fantasy", locale: "fr", npc_fields: { "fields" => [hit_points] })
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" }, sheet_template:).call
    @innkeeper = @game_table.characters.create!(kind: :npc, name: "Aubergiste")
    @tavern = add_map("Taverne")
    @cellar = add_map("Cave")
  end

  test "the tokens beyond one a map are counted, in play and at the start" do
    put_tokens(@tavern, 3)
    put_tokens(@cellar, 1)
    @cellar.update_columns(layout: @cellar.layout.merge("tokens" => starting_tokens(2)))

    assert_equal 3, @innkeeper.tokens_beyond_one_a_map
  end

  test "made one of a kind, it keeps the first token put on each map and loses the others" do
    first, = put_tokens(@tavern, 3)
    @cellar.update_columns(layout: @cellar.layout.merge("tokens" => starting_tokens(2)))

    @innkeeper.update!(one_of_a_kind: true)

    assert_equal [first], @tavern.board_tokens.reload.to_a
    starting_cells = @cellar.reload.layout["tokens"].map { |token| token.values_at("column", "row") }
    assert_equal [[0, 0]], starting_cells
    assert_equal 0, @innkeeper.tokens_beyond_one_a_map
  end

  test "the tokens of other characters stay" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    put_tokens(@tavern, 2)
    @tavern.board_tokens.create!(character: goblin, column: 5, row: 5)
    @tavern.board_tokens.create!(character: goblin, column: 6, row: 5)

    @innkeeper.update!(one_of_a_kind: true)

    assert_equal 2, @tavern.board_tokens.where(character: goblin).count
  end

  test "made one of a kind, it takes the sheet of its token on the board, shared by all its tokens" do
    board_token, = put_tokens(@tavern, 1)
    board_token.update_columns(sheet: { "hp" => { "current" => 3, "max" => 9 } })
    cellar_token, = put_tokens(@cellar, 1)
    @game_table.update_columns(board_game_map_id: @tavern.id)

    @innkeeper.update!(one_of_a_kind: true)

    assert_equal({ "hp" => { "current" => 3, "max" => 9 } }, @innkeeper.reload.sheet)
    assert_empty board_token.reload.sheet
    assert_empty cellar_token.reload.sheet
  end

  test "made one of a kind without a token on the board, it keeps its own sheet" do
    @innkeeper.update_columns(sheet: { "hp" => { "current" => 9, "max" => 9 } })
    cellar_token, = put_tokens(@cellar, 1)
    cellar_token.update_columns(sheet: { "hp" => { "current" => 1, "max" => 9 } })
    @game_table.update_columns(board_game_map_id: @tavern.id)

    @innkeeper.update!(one_of_a_kind: true)

    assert_equal 9, @innkeeper.reload.sheet.dig("hp", "current")
  end

  test "no longer one of a kind, each of its tokens gets a copy of the shared sheet" do
    @innkeeper.update_columns(one_of_a_kind: true, sheet: { "hp" => { "current" => 4, "max" => 9 } })
    tavern_token, = put_tokens(@tavern, 1)

    @innkeeper.update!(one_of_a_kind: false)

    assert_equal 4, tavern_token.reload.sheet.dig("hp", "current")
  end

  private

  def add_map(name)
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @game_table.game_maps.create!(name:, columns: 10, rows: 10,
                                  layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
  end

  def put_tokens(game_map, count)
    count.times.map { |column| game_map.board_tokens.create!(character: @innkeeper, column:, row: 0) }
  end

  def starting_tokens(count)
    count.times.map { |column| { "character_id" => @innkeeper.id, "column" => column, "row" => 0 } }
  end
end
