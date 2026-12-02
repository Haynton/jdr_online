require "test_helper"
require "turbo/broadcastable/test_helper"

# Who is in the game room: the chat says who comes in, a green dot says who is there (its marker sent again to the
# table when it changes); leaving only turns the dot off, never written in the chat. Coming back within 15 seconds
# (a refresh, a short cut of the network, a restart of all the servers) changes nothing
class RoomPresencesTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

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

  test "coming in lights the marker of every place, for the whole table" do
    broadcasts = capture_turbo_stream_broadcasts(@game_table) { arrive(@player, at: @start) }

    markers = broadcasts.select { |stream| stream["action"] == "replace" }
    assert_equal %W[video-presence-#{@player.id} combat-presence-#{@player.id} tokens-presence-#{@player.id}
                    map_editor-presence-#{@player.id}], markers.map { |stream| stream["target"] }
    assert markers.all? { |stream| stream.at_css("template span[data-in-room]") }
  end

  test "who has said nothing for 15 seconds has left: the dot goes off, nothing is written in the chat" do
    arrive(@player, at: @start)
    arrive(@game_master, at: @start)
    arrive(@game_master, at: @start + 14.seconds)
    assert @player.reload.in_room?

    broadcasts = capture_turbo_stream_broadcasts(@game_table) { arrive(@game_master, at: @start + 20.seconds) }

    assert_not @player.reload.in_room?
    assert_equal 2, events.size
    assert_equal RoomPresences::PLACES.size, broadcasts.size
    assert broadcasts.none? { |stream| stream.at_css("template span[data-in-room]") }
  end

  test "a room opened again within 15 seconds changes nothing" do
    arrive(@player, at: @start)

    assert_empty capture_turbo_stream_broadcasts(@game_table) { arrive(@player, at: @start + 12.seconds) }
    assert_equal 1, events.size
  end

  test "after a restart of all the servers, nobody counts as gone before 15 seconds, who comes back changes nothing" do
    arrive(@player, at: @start)
    arrive(@game_master, at: @start)

    arrive(@game_master, at: @start + 40.seconds)
    arrive(@player, at: @start + 50.seconds)
    keep_room_open(@game_master, @player, from: @start + 50.seconds, to: @start + 70.seconds)

    assert @player.reload.in_room?
    assert_equal %w[entered_room game_master_entered_room], events.map(&:first)
  end

  test "after a restart, who does not come back within 15 seconds has left" do
    arrive(@player, at: @start)
    arrive(@game_master, at: @start)

    arrive(@game_master, at: @start + 40.seconds)
    assert @player.reload.in_room?

    keep_room_open(@game_master, from: @start + 40.seconds, to: @start + 56.seconds)
    assert_not @player.reload.in_room?
  end

  private

  # The rooms say they are open every 5 seconds (GameTableChannel), the beat of the servers with them
  def keep_room_open(*participations, from:, to:)
    moment = from + CableHeartbeat::EVERY
    while moment < to
      participations.each { |participation| arrive(participation, at: moment) }
      moment += CableHeartbeat::EVERY
    end
    participations.each { |participation| arrive(participation, at: to) }
  end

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
