require "application_system_test_case"

# The music the game master starts reaches the page of a player in the game room (JukeboxSender, jukebox_controller.js)
class JukeboxRoomTest < ApplicationSystemTestCase
  include JukeboxAudio

  setup do
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, locale: "fr")
    game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: game_master, role: :game_master)
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: player, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
  end

  test "the music the game master plays reaches the page of a player" do
    open_room
    watch_audio

    JukeboxPlayer.new(@game_table, now: 45.seconds.ago).call("play", track_key: TRACK.key)

    page.document.synchronize do
      position = page.evaluate_script("window.jukeboxAudio?.currentTime || 0")
      raise Capybara::ExpectationNotMet unless (position - 45).abs < 2
    end
  end

  test "the game master sees in « En cours » the credit of the track and where it is" do
    JukeboxPlayer.new(@game_table, now: 45.seconds.ago).call("play", track_key: TRACK.key)
    open_room(as: "maitre@example.com")

    wait_for_controller("[data-controller~=game-room-panels]", "game-room-panels")
    find("[aria-controls='game-room-panel-jukebox']").click

    within("##{JukeboxSender::NOW_PLAYING_ID}") do
      assert_text "« Epic Boss Battle » · Juhani Junkala"
      # 45 s in, and a little more while a loaded Chrome opens the room
      assert_selector "[data-controller=jukebox-timer]", text: %r{\A(0:[45]\d|1:[0-2]\d) / 2:03\z}
    end
  end

  test "a track ended without its loop shows « Terminé », and « Rejouer depuis le début » starts it again" do
    started = 3.minutes.ago
    JukeboxPlayer.new(@game_table, now: started).call("play", track_key: TRACK.key)
    JukeboxPlayer.new(@game_table, now: started).call("loop", loop: false)
    open_room(as: "maitre@example.com")

    wait_for_controller("[data-controller~=game-room-panels]", "game-room-panels")
    find("[aria-controls='game-room-panel-jukebox']").click

    within("##{JukeboxSender::NOW_PLAYING_ID}") do
      assert_text "Terminé"
      assert_no_selector "button[aria-label='Pause']"
      assert_no_selector "button[aria-label='En boucle']"
      find("button[aria-label='Rejouer depuis le début']").click

      assert_no_text "Terminé"
      assert_selector "button[aria-label='Pause']"
      assert_selector "button[aria-label='En boucle']"
      assert_no_selector "button[aria-label='Rejouer depuis le début']"
    end
  end

  test "a page never touched asks for the music, and one click on « Activer la musique » lets it be heard" do
    JukeboxPlayer.new(@game_table, now: 20.seconds.ago).call("play", track_key: TRACK.key)
    watch_audio_from_the_start
    open_room

    find("[data-controller=jukebox-prompt] button", text: "Activer la musique").click

    assert_selector "[data-controller=jukebox-prompt]", visible: :hidden
    page.document.synchronize do
      raise Capybara::ExpectationNotMet unless page.evaluate_script("window.jukeboxGain.gain.value").positive?
    end
  ensure
    forget_audio
  end

  private

  def open_room(as: "joueur@example.com")
    visit new_user_session_path
    fill_in "user_email", with: as
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("##{JukeboxSender::ELEMENT_ID}", "jukebox")
  end
end
