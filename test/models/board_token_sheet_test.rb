require "test_helper"

class BoardTokenSheetTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "sheetkeeper@example.com", username: "sheetkeeper", password: TEST_PASSWORD)
    sheet_template = SheetTemplate.create!(name: "Fantasy", locale: "fr")
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" }, sheet_template:).call
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    @goblin.update_columns(sheet: { "hp" => { "current" => 7, "max" => 7 } })
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                            layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
  end

  test "each token put keeps the character it comes from and a copy of its sheet of its own" do
    first = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    second = @tavern.board_tokens.create!(character: @goblin, column: 2, row: 1)

    assert_equal [@goblin, @goblin], [first.character, second.character]
    assert_equal @goblin.sheet, second.sheet
    assert_equal 1, @game_table.characters.monster.count

    first.sheet["hp"]["current"] = 2
    first.save!
    assert_equal [7, 7], [second.reload.sheet.dig("hp", "current"), @goblin.reload.sheet.dig("hp", "current")]
  end

  test "a sheet changed after a token was put does not change that token" do
    token = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    @goblin.update_columns(sheet: { "hp" => { "current" => 12, "max" => 12 } })

    assert_equal 7, token.reload.sheet.dig("hp", "current")
    assert_equal 12, @tavern.board_tokens.create!(character: @goblin, column: 2, row: 1).sheet.dig("hp", "max")
  end

  test "a character one of a kind gets a copy of its sheet too, and one token on the map" do
    @goblin.update_columns(one_of_a_kind: true)
    token = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    second = @tavern.board_tokens.build(character: @goblin, column: 2, row: 1)

    assert_equal @goblin.sheet, token.sheet
    assert_not second.save
    assert second.errors.of_kind?(:character, :already_on_the_map)
  end

  test "the tokens of a character are numbered in the order they are shown, never twice the same number" do
    first = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1, hidden: false)
    second = @tavern.board_tokens.create!(character: @goblin, column: 2, row: 1, hidden: false)
    second.destroy!
    third = @tavern.board_tokens.create!(character: @goblin, column: 3, row: 1, hidden: false)

    assert_equal [1, 3], [first.number, third.number]
  end
end
