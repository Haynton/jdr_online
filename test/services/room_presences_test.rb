require "test_helper"

# Who comes into the game room and who leaves, written in its chat: coming back within 15 seconds (a refresh, a short
# cut of the network) says nothing
class RoomPresencesTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @game_master = join("maitre", :game_master)
    @player = join("joueur", :player)
    @player.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @start = Time.zone.local(2026, 12, 1, 20, 0, 0)
  end

  test "coming in is written once, under the name of the character, « Le MJ » for the game master" do
    arrive(@player, at: @start)
    arrive(@player, at: @start + 5.seconds)
    arrive(@game_master, at: @start + 6.seconds)

    assert_equal [["entered_room", { "person" => "Aria" }], ["game_master_entered_room", {}]], events
  end

  test "leaving is written once the room has said nothing for 15 seconds, by a room still open" do
    arrive(@player, at: @start)
    arrive(@game_master, at: @start)

    arrive(@game_master, at: @start + 14.seconds)
    assert_equal 2, events.size

    arrive(@game_master, at: @start + 20.seconds)
    assert_equal ["left_room", { "person" => "Aria" }], events.last
    assert_not @player.reload.in_room?
  end

  test "a room opened again within 15 seconds says nothing; later, the one who left is written before the newcomer" do
    arrive(@player, at: @start)
    arrive(@player, at: @start + 12.seconds)
    assert_equal 1, events.size

    arrive(@game_master, at: @start + 1.hour)
    assert_equal %w[entered_room left_room game_master_entered_room], events.map(&:first)
  end

  private

  def arrive(participation, at:)
    RoomPresences::Arrival.new(participation, now: at).call
  end

  def events
    @game_table.chat_messages.order(:id).map { |line| [line.event_key, line.event_params] }
  end

  def join(username, role)
    user = User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD)
    @game_table.participations.create!(user: user, role: role, status: :accepted)
  end
end
