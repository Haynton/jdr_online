require "test_helper"

class CharacterOneOfAKindTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte", template_snapshot: { "character_fields" => { "fields" => [] } })
  end

  test "an enemy or an NPC is not one of a kind until the game master says so" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    innkeeper = @game_table.characters.create!(kind: :npc, name: "Maître Hobb")

    assert_not_predicate goblin, :one_of_a_kind?
    assert_not_predicate innkeeper, :one_of_a_kind?

    innkeeper.update!(one_of_a_kind: true)

    assert_predicate innkeeper.reload, :one_of_a_kind?
  end

  test "a companion and a player character are always one of a kind" do
    owl = @game_table.characters.create!(kind: :companion, name: "Chouette")
    user = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user:, role: :player)
    elowen = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Elowen")

    assert_predicate owl, :one_of_a_kind?
    assert_predicate elowen, :one_of_a_kind?
  end
end
