require "test_helper"

# « /mp Aria … » (« /w » too, in any language): a private message to who is named, by the name of their character, their
# username, or « MJ » / « GM » for the game master; the longest name at the start wins
class PrivateMessageCommandTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @game_master = join("maitre", :game_master)
    @author = join("joueur", :player, character: "Bruno")
    @aria = join("aria42", :player, character: "Aria la Rouge")
  end

  test "a message without the command is for the whole table" do
    result = read("Bonsoir à tous")

    assert_nil result.recipient
    assert_equal "Bonsoir à tous", result.text
  end

  test "the name of a character may have spaces, any case; the username and « /w » work too" do
    ["/mp Aria la Rouge Le coffre est piégé.", "/MP aria LA rouge Le coffre est piégé.",
     "/w aria42 Le coffre est piégé."].each do |typed|
      result = read(typed)

      assert_equal @aria, result.recipient, typed
      assert_equal "Le coffre est piégé.", result.text
    end
  end

  test "the game master is « MJ » or « GM »" do
    result = read("/mp MJ Psst")
    assert_equal [@game_master, "Psst"], [result.recipient, result.text]
    assert_equal @game_master, read("/w gm Psst").recipient
  end

  test "a name nobody at the table has, or no name, is told; one cannot write to oneself" do
    assert_equal "Gandalf", read("/mp Gandalf Bonjour").unknown_name
    assert_equal "", read("/mp").unknown_name
    assert_equal "Bruno", read("/mp Bruno Moi-même").unknown_name
  end

  private

  def read(typed)
    PrivateMessageCommand.new(@author, typed).call
  end

  def join(username, role, character: nil)
    user = User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: user, role: role, status: :accepted)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: character) if character
    participation
  end
end
