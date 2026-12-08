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

  test "nothing that plays gives only the time of the server" do
    travel_to Time.utc(2026, 12, 8, 20) do
      assert_equal({ "server_now" => "2026-12-08T20:00:00.000Z" }, jukebox_page_state(@game_table))
    end
  end
end
