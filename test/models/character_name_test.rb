require "test_helper"

# Two player characters of a table never share a name, without the case nor the accents, and « MJ » / « GM » are kept
# for the game master: « /mp Élise » in the chat always finds one person
class CharacterNameTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @elise = join("elise").create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Élise")
    @other = join("autre")
  end

  test "a name already taken at the table is refused, whatever its case and its accents" do
    ["Élise", "elise", "ELISE", " Elise "].each do |name|
      character = @other.build_character(game_table: @game_table, kind: :pc, status: :complete, name: name)

      assert character.tap(&:validate).errors.of_kind?(:name, :taken_at_table), name
    end
  end

  test "names in other alphabets are told apart, and still without their accents" do
    @elise.update!(name: "さくら")
    yuki = @other.build_character(game_table: @game_table, kind: :pc, status: :complete, name: "ゆうき")

    assert yuki.tap(&:validate).errors.exclude?(:name)
    assert_not_equal PlayedName.key("Дмитрий"), PlayedName.key("Алексей")
    assert_equal PlayedName.key("Ἀχιλλεύς"), PlayedName.key("αχιλλευς")
    assert_not_equal PlayedName.key("がく"), PlayedName.key("かく")
    assert_not_equal PlayedName.key("कुमार"), PlayedName.key("कमार")
  end

  test "« MJ » and « GM » are kept for the game master" do
    %w[MJ mj GM Gm].each do |name|
      character = @other.build_character(game_table: @game_table, kind: :pc, status: :complete, name: name)

      assert character.tap(&:validate).errors.of_kind?(:name, :reserved), name
    end
  end

  test "the same name at another table, an NPC of the table, a character keeping its own name are fine" do
    elsewhere = GameTable.create!(name: "Ailleurs")
    participation = elsewhere.participations.create!(user: @other.user, role: :player)
    other_table = participation.build_character(game_table: elsewhere, kind: :pc, status: :complete, name: "Élise")
    npc = @game_table.characters.build(kind: :npc, status: :complete, name: "Élise")

    assert_not other_table.tap(&:validate).errors.include?(:name)
    assert_not npc.tap(&:validate).errors.include?(:name)
    assert @elise.tap(&:validate).errors.exclude?(:name)
  end

  private

  def join(username)
    user = User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD)
    @game_table.participations.create!(user: user, role: :player)
  end
end
