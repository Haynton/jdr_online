require "test_helper"
require "turbo/broadcastable/test_helper"

# The music of the table stops when the game master leaves the game room (RoomPresences::Departures), not when a
# player leaves, nor when the game master comes back within 15 seconds (a refresh of the page)
class MusicOnDepartureTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @game_master = join("maitre", :game_master)
    @player = join("joueur", :player)
    @player.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    @start = Time.zone.local(2026, 12, 8, 20, 0, 0)
    arrive(@game_master, at: @start)
    arrive(@player, at: @start)
  end

  test "the game master gone for 20 seconds: the music stops for the whole table" do
    JukeboxPlayer.new(@game_table, now: @start).call("play", track_key: "epic_boss_battle")

    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      keep_room_open(@player, from: @start, to: @start + 20.seconds)
    end

    assert_nil @game_table.reload.jukebox_state["source"]
    assert(broadcasts.any? { |stream| stream["target"] == JukeboxSender::ELEMENT_ID })
  end

  test "a player gone: the music goes on" do
    JukeboxPlayer.new(@game_table, now: @start).call("play", track_key: "epic_boss_battle")

    keep_room_open(@game_master, from: @start, to: @start + 20.seconds)

    assert_not @player.reload.in_room?
    assert_equal "epic_boss_battle", @game_table.reload.jukebox_state.dig("source", "key")
  end

  test "the game master back within 15 seconds: the music goes on" do
    JukeboxPlayer.new(@game_table, now: @start).call("play", track_key: "epic_boss_battle")

    keep_room_open(@player, from: @start, to: @start + 10.seconds)
    keep_room_open(@player, @game_master, from: @start + 10.seconds, to: @start + 30.seconds)

    assert_equal "epic_boss_battle", @game_table.reload.jukebox_state.dig("source", "key")
  end

  test "the game master gone with nothing playing: nothing is sent for the music" do
    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      keep_room_open(@player, from: @start, to: @start + 20.seconds)
    end

    assert_not @game_master.reload.in_room?
    assert(broadcasts.none? { |stream| stream["target"] == JukeboxSender::ELEMENT_ID })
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

  def join(username, role)
    user = User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD)
    @game_table.participations.create!(user: user, role: role, status: :accepted)
  end
end
