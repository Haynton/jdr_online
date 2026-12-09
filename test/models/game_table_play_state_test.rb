require "test_helper"

# The state of the game in progress (game_tables.play_state): one key per feature, each changed alone under the lock
# of the table, so that a feature never wipes out the keys of the others
class GameTablePlayStateTest < ActiveSupport::TestCase
  STORM = { "weather" => { "kind" => "storm" } }.freeze

  setup do
    @game_table = GameTable.create!(name: "La Crypte", play_state: STORM)
  end

  test "a command of the jukebox leaves the other keys of the state of the game as they are" do
    JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
    assert_equal "epic_boss_battle", @game_table.reload.jukebox_state.dig("source", "key")
    assert_equal STORM["weather"], @game_table.play_state["weather"]

    JukeboxPlayer.new(@game_table).call("stop")
    assert_equal %w[jukebox weather], @game_table.reload.play_state.keys.sort
    assert_equal STORM["weather"], @game_table.play_state["weather"]
  end

  test "a key changed from an old copy of the table keeps what another copy wrote meanwhile" do
    old_copy = GameTable.find(@game_table.id)
    @game_table.change_play_state("countdown") { { "ends_at" => "2026-12-08T21:00:00.000Z" } }

    old_copy.change_play_state("jukebox") { { "loop" => true } }

    assert_equal %w[countdown jukebox weather], @game_table.reload.play_state.keys.sort
  end

  test "a key given an empty state is taken out" do
    @game_table.change_play_state("weather") { {} }

    assert_empty @game_table.reload.play_state
  end

  test "a table where nothing plays has an empty jukebox" do
    assert_empty @game_table.jukebox_state
  end
end
