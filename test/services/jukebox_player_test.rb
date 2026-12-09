require "test_helper"

# The music of a table (JukeboxPlayer): only the track and when it started are kept, a pause moves that start on when
# the track resumes, and no track means nothing plays
class JukeboxPlayerTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
    @start = Time.utc(2026, 12, 8, 20, 0, 0)
  end

  test "playing a track keeps its key, when it started, and loops it" do
    command("play", at: @start, track_key: "epic_boss_battle")

    expected = { "source" => { "kind" => "library", "key" => "epic_boss_battle" },
                 "started_at" => "2026-12-08T20:00:00.000Z", "paused_at" => nil, "loop" => true, "loop_off_at" => nil }
    assert_equal expected, jukebox
  end

  test "a track the registry does not know is refused and changes nothing" do
    assert_raises(JukeboxPlayer::UnknownTrack) { command("play", at: @start, track_key: "song_of_the_sirens") }
    assert_empty jukebox
  end

  test "a command it does not know is refused" do
    assert_raises(JukeboxPlayer::UnknownCommand) { command("rewind", at: @start) }
  end

  test "a pause keeps when it was paused" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("pause", at: @start + 30.seconds)

    assert_equal "2026-12-08T20:00:30.000Z", jukebox["paused_at"]
  end

  test "resuming moves the start on by the time of the pause, so the track goes on where it was" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("pause", at: @start + 30.seconds)
    command("resume", at: @start + 5.minutes)

    assert_equal "2026-12-08T20:04:30.000Z", jukebox["started_at"]
    assert_nil jukebox["paused_at"]
  end

  test "a pause or a resume with nothing to do changes nothing" do
    command("pause", at: @start)
    assert_empty jukebox

    command("play", at: @start, track_key: "epic_boss_battle")
    command("resume", at: @start + 10.seconds)
    command("pause", at: @start + 20.seconds)
    command("pause", at: @start + 40.seconds)

    assert_equal "2026-12-08T20:00:00.000Z", jukebox["started_at"]
    assert_equal "2026-12-08T20:00:20.000Z", jukebox["paused_at"]
  end

  test "stopping means nothing plays" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("stop", at: @start + 10.seconds)

    assert_empty jukebox
  end

  test "the loop is turned off and on, and kept when another track starts" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("loop", at: @start + 5.minutes, loop: false)
    assert_equal [false, "2026-12-08T20:05:00.000Z"], jukebox.values_at("loop", "loop_off_at")

    command("play", at: @start + 6.minutes, track_key: "epic_boss_battle")
    assert_equal [false, "2026-12-08T20:06:00.000Z"], jukebox.values_at("loop", "loop_off_at")

    command("loop", at: @start + 7.minutes, loop: true)
    assert_equal [true, nil], jukebox.values_at("loop", "loop_off_at")
  end

  test "resuming moves on the moment the loop was turned off too, so the track ends the same pass" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("loop", at: @start + 5.minutes, loop: false)
    command("pause", at: @start + 6.minutes)
    command("resume", at: @start + 10.minutes)

    assert_equal %w[2026-12-08T20:04:00.000Z 2026-12-08T20:09:00.000Z], jukebox.values_at("started_at", "loop_off_at")
  end

  test "a loop turned off during a pause is turned off where the track was paused, never a pass later" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("pause", at: @start + 6.minutes)
    command("loop", at: @start + 8.minutes, loop: false)
    assert_equal "2026-12-08T20:06:00.000Z", jukebox["loop_off_at"]

    command("resume", at: @start + 10.minutes)
    assert_equal %w[2026-12-08T20:04:00.000Z 2026-12-08T20:10:00.000Z], jukebox.values_at("started_at", "loop_off_at")
  end

  test "replaying starts the same track again from now, its loop kept off" do
    command("play", at: @start, track_key: "victory_fanfare")
    command("loop", at: @start, loop: false)
    command("replay", at: @start + 2.minutes)

    expected = { "source" => { "kind" => "library", "key" => "victory_fanfare" },
                 "started_at" => "2026-12-08T20:02:00.000Z", "paused_at" => nil, "loop" => false,
                 "loop_off_at" => "2026-12-08T20:02:00.000Z" }
    assert_equal expected, jukebox
  end

  test "replaying while nothing plays is refused and changes nothing" do
    assert_raises(JukeboxPlayer::UnknownTrack) { command("replay", at: @start) }
    assert_empty jukebox
  end

  test "each change takes the next number, kept when the music stops" do
    command("play", at: @start, track_key: "epic_boss_battle")
    command("pause", at: @start + 10.seconds)
    command("stop", at: @start + 20.seconds)

    assert_equal({ "version" => 3 }, @game_table.reload.jukebox_state)
  end

  test "the loop is not written while nothing plays" do
    command("loop", at: @start, loop: false)

    assert_empty jukebox
  end

  private

  def command(name, at:, **)
    JukeboxPlayer.new(@game_table, now: at).call(name, **)
  end

  def jukebox
    @game_table.reload.jukebox_state.except("version")
  end
end
