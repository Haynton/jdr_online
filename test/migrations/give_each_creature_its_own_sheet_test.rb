require "test_helper"
require Rails.root.join("db/migrate/20261205200000_give_each_creature_its_own_sheet")

# An NPC or an enemy put as copies becomes as many creatures one of a kind: the n-th token of each map is its n-th
# creature, the same on every map (decision of Anthony, 5 December), with what its token kept
class GiveEachCreatureItsOwnSheetTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", gm_notes: "Fuit à la moitié de ses PV")
    # A table without template checks no field: the sheet is written as the template of a game would have it
    @goblin.update_columns(sheet: { "hp" => hit_points(7) })
    @cave = @game_table.game_maps.create!(name: "Grotte", columns: 10, rows: 10, layout: room_layout)
    @village = @game_table.game_maps.create!(name: "Village", columns: 10, rows: 10, layout: room_layout)
  end

  test "the n-th goblin of each map is the same creature, which takes what its token kept" do
    first_token, second_token = put_two_goblins_in_the_cave
    draw_tokens(@village, [@goblin, @goblin, @goblin])

    GiveEachCreatureItsOwnSheet.new.up

    goblins = @game_table.characters.where(kind: "monster").order(:id).to_a
    assert_equal 3, goblins.size
    assert(goblins.all?(&:one_of_a_kind?))
    assert_equal [@goblin.id, goblins.second.id], [first_token.reload.character_id, second_token.reload.character_id]
    assert_equal [@goblin.id, goblins.second.id], drawn_character_ids(@cave)
    assert_equal goblins.map(&:id), drawn_character_ids(@village)

    assert_equal ["Grishnak", hit_points(7, current: 3), []], what_it_keeps(@goblin.reload)
    assert_equal ["Gobelin", hit_points(7), ["prone"]], what_it_keeps(goblins.second)
    assert_equal ["Gobelin", hit_points(7), []], what_it_keeps(goblins.third)
    assert_equal "Fuit à la moitié de ses PV", goblins.third.gm_notes
  end

  test "its tokens keep nothing of the sheet any more" do
    tokens = put_two_goblins_in_the_cave

    GiveEachCreatureItsOwnSheet.new.up

    tokens.each(&:reload)
    assert_equal [[nil, {}, []]] * 2, tokens.map { |token| [token.name, token.sheet, token.conditions] }
  end

  test "a copy without tokens becomes a creature not put yet, a character one of a kind is left as it is" do
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    chief = @game_table.characters.create!(kind: :npc, name: "Chef", one_of_a_kind: true)
    @cave.board_tokens.create!(character: chief, column: 1, row: 1)

    GiveEachCreatureItsOwnSheet.new.up

    assert wolf.reload.one_of_a_kind?
    assert_equal 1, @game_table.characters.where(name: "Chef").count
  end

  private

  def put_two_goblins_in_the_cave
    draw_tokens(@cave, [@goblin, @goblin])
    first_token = @cave.board_tokens.create!(character: @goblin, column: 0, row: 0)
    second_token = @cave.board_tokens.create!(character: @goblin, column: 1, row: 0)
    first_token.update_columns(name: "Grishnak", sheet: { "hp" => hit_points(7, current: 3) })
    second_token.update_columns(conditions: ["prone"])
    [first_token, second_token]
  end

  def draw_tokens(map, characters)
    tokens = characters.each_with_index.map do |character, index|
      { "character_id" => character.id, "column" => index, "row" => 0 }
    end
    map.update_columns(layout: map.layout.merge("tokens" => tokens))
  end

  def drawn_character_ids(map)
    map.reload.layout["tokens"].pluck("character_id")
  end

  def what_it_keeps(creature)
    [creature.name, creature.sheet["hp"], creature.conditions]
  end

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def hit_points(max, current: max)
    { "current" => current, "max" => max }
  end
end
