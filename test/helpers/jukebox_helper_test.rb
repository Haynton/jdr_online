require "test_helper"

# What a page of the game room gets to play the music of its table: the address of the file, never its key, and the
# time of the server
class JukeboxHelperTest < ActionView::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte")
  end

  test "a track that plays gives the address of its file, when it started, its pause, its loop" do
    JukeboxPlayer.new(@game_table, now: Time.utc(2026, 12, 8, 20)).call("play", track_key: "epic_boss_battle")

    travel_to Time.utc(2026, 12, 8, 20, 1) do
      state = jukebox_page_state(@game_table)

      assert_match %r{/jukebox/epic_boss_battle.*\.m4a}, state["url"]
      assert_equal ["2026-12-08T20:00:00.000Z", nil, true], state.values_at("started_at", "paused_at", "loop")
      assert_equal "2026-12-08T20:01:00.000Z", state["server_now"]
      assert_not state.key?("source")
    end
  end

  test "what plays, named by its mood, paused or not, looping or not" do
    I18n.with_locale(:fr) do
      assert_nil jukebox_playing_track(@game_table)

      JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
      track = jukebox_playing_track(@game_table)
      assert_equal "Combat", jukebox_track_name(track)
      assert_not jukebox_paused?(@game_table)
      assert jukebox_looping?(@game_table)

      JukeboxPlayer.new(@game_table).call("pause")
      JukeboxPlayer.new(@game_table).call("loop", loop: false)
      assert jukebox_paused?(@game_table)
      assert_not jukebox_looping?(@game_table)
    end
  end

  test "the credit of a track says only what it knows of itself" do
    I18n.with_locale(:fr) do
      assert_equal "« Epic Boss Battle » · Juhani Junkala", jukebox_track_credit(credited_track)
      assert_equal "« Epic Boss Battle »", jukebox_track_credit(credited_track(author: ""))
      assert_equal "Juhani Junkala", jukebox_track_credit(credited_track(title: nil))
      assert_nil jukebox_track_credit(credited_track(title: "", author: nil))
    end
  end

  test "a loop turned off gives the moment, which says the last pass" do
    JukeboxPlayer.new(@game_table, now: Time.utc(2026, 12, 8, 20)).call("play", track_key: "epic_boss_battle")
    JukeboxPlayer.new(@game_table, now: Time.utc(2026, 12, 8, 20, 5)).call("loop", loop: false)

    assert_equal "2026-12-08T20:05:00.000Z", jukebox_page_state(@game_table)["loop_off_at"]
  end

  test "nothing that plays gives only the time of the server" do
    travel_to Time.utc(2026, 12, 8, 20) do
      assert_equal({ "server_now" => "2026-12-08T20:00:00.000Z" }, jukebox_page_state(@game_table))
    end
  end

  private

  def credited_track(**credits)
    JukeboxTracks.find("epic_boss_battle").with(**credits)
  end
end
