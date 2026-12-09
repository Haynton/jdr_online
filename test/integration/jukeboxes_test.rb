require "test_helper"
require "turbo/broadcastable/test_helper"

# The game master plays music to the table from the game room (GameTables::JukeboxesController): what plays goes to
# the whole table, and again to a page that lost its connection (RoomResync)
class JukeboxesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "the game master plays a track, and its state goes to the whole table" do
    sign_in @game_master

    broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      patch game_table_jukebox_path(@game_table), params: { command: "play", track_key: "epic_boss_battle" },
                                                  as: :turbo_stream
    end

    assert_response :ok
    assert_equal "epic_boss_battle", @game_table.reload.jukebox_state.dig("source", "key")
    stream = broadcasts.find { |broadcast| broadcast["target"] == JukeboxSender::ELEMENT_ID }
    assert_equal %w[replace morph], [stream["action"], stream["method"]]
    assert_match(/data-jukebox-version="1".*epic_boss_battle/m, stream.to_html)
  end

  test "the game master turns the loop off" do
    sign_in @game_master
    patch game_table_jukebox_path(@game_table), params: { command: "play", track_key: "epic_boss_battle" },
                                                as: :turbo_stream

    patch game_table_jukebox_path(@game_table), params: { command: "loop", loop: "false" }, as: :turbo_stream

    assert_equal false, @game_table.reload.jukebox_state["loop"]
  end

  test "a player may not change the music" do
    sign_in @player

    patch game_table_jukebox_path(@game_table), params: { command: "play", track_key: "epic_boss_battle" },
                                                as: :turbo_stream

    assert_response :not_found
    assert_empty @game_table.reload.jukebox_state
  end

  test "a track or a command the jukebox does not know is refused" do
    sign_in @game_master

    patch game_table_jukebox_path(@game_table), params: { command: "play", track_key: "song_of_the_sirens" },
                                                as: :turbo_stream
    assert_response :unprocessable_content

    patch game_table_jukebox_path(@game_table), params: { command: "rewind" }, as: :turbo_stream
    assert_response :unprocessable_content
    assert_empty @game_table.reload.jukebox_state
  end

  test "the game room holds what plays" do
    JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
    sign_in @player

    get game_table_path(@game_table)

    assert_select "[data-controller=jukebox][data-jukebox-state-value*=?]", "epic_boss_battle"
    assert_select "[data-controller=jukebox-prompt][hidden] button", text: /Activer la musique/
  end

  test "each player sets the volume of the music in « Visio et son », even at a table without a call" do
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-settings-section-video label[for=game-room-music-volume]", text: "Volume de la musique"
    assert_select "#game-room-settings-section-video [data-controller=music-volume] input[type=range]"
  end

  test "the game master has « Jukebox »: one track per mood, what plays" do
    JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
    sign_in @game_master

    get game_table_path(@game_table)

    assert_select "#game-room-panel-jukebox" do
      assert_select "##{JukeboxSender::NOW_PLAYING_ID}:has([data-controller=jukebox-timer])", text: /Battle » · Juhani/
      assert_select "button[aria-pressed=true][aria-label=?][title=?]", "En boucle", "En boucle"
      assert_select "button[aria-label=?]:not([aria-pressed])", "Pause"
      assert_select "button[aria-label=?]", "Jouer « Combat »"
    end
  end

  test "a player has no « Jukebox »" do
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-panel-jukebox", count: 0
    assert_select "##{JukeboxSender::NOW_PLAYING_ID}", count: 0
  end

  test "what plays in « Jukebox » goes to the game master only" do
    broadcasts = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
    end
    table_broadcasts = capture_turbo_stream_broadcasts(@game_table) do
      JukeboxPlayer.new(@game_table).call("pause")
    end

    assert(broadcasts.any? { |broadcast| broadcast["target"] == JukeboxSender::NOW_PLAYING_ID })
    assert(table_broadcasts.none? { |broadcast| broadcast["target"] == JukeboxSender::NOW_PLAYING_ID })
  end

  test "after a lost connection, the game master gets what plays in « Jukebox », a player does not" do
    sign_in @game_master
    get game_table_room_state_path(@game_table), as: :turbo_stream
    assert_select "turbo-stream[target=#{JukeboxSender::NOW_PLAYING_ID}][method=morph]"
    assert_select "turbo-stream template [data-controller=jukebox-timer]", count: 0

    sign_in @player
    get game_table_room_state_path(@game_table), as: :turbo_stream
    assert_select "turbo-stream[target=#{JukeboxSender::NOW_PLAYING_ID}]", count: 0
  end

  test "a page that lost its connection gets what plays again" do
    JukeboxPlayer.new(@game_table).call("play", track_key: "epic_boss_battle")
    sign_in @player

    get game_table_room_state_path(@game_table), as: :turbo_stream

    assert_select "turbo-stream[target=#{JukeboxSender::ELEMENT_ID}][method=morph] template " \
                  "[data-jukebox-state-value*=?]", "epic_boss_battle"
  end
end
