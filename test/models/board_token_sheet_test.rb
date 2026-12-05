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

  test "a token keeps no copy of the sheet: it reads its creature's, which a change reaches at once" do
    token = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    @goblin.update_columns(sheet: { "hp" => { "current" => 12, "max" => 12 } })

    assert_empty token.reload.read_attribute(:sheet)
    assert_equal 12, token.character.sheet.dig("hp", "current")
    assert_equal 1, @game_table.characters.monster.count
  end

  test "a creature stands once on a map, and on several maps with one sheet" do
    @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
    second = @tavern.board_tokens.build(character: @goblin, column: 2, row: 1)
    cave = @game_table.game_maps.create!(name: "Grotte", columns: 10, rows: 10, layout: @tavern.layout)

    assert_not second.save
    assert second.errors.of_kind?(:character, :already_on_the_map)
    assert cave.board_tokens.create!(character: @goblin, column: 1, row: 1)
  end

  test "the creatures of the same name are numbered in the order they are shown, never twice the same number" do
    first, second, third = [1, 2, 3].map do |column|
      @tavern.board_tokens.create!(character: another_goblin, column:, row: 1, hidden: false)
    end
    second.destroy!
    fourth = @tavern.board_tokens.create!(character: another_goblin, column: 4, row: 1, hidden: false)

    assert_equal [1, 3, 4], [first.number, third.number, fourth.number]
  end

  private

  def another_goblin
    @game_table.characters.create!(kind: :monster, name: "Gobelin")
  end
end
