require "application_system_test_case"

# The music the game master starts reaches the page of a player in the game room (JukeboxSender, jukebox_controller.js)
class JukeboxRoomTest < ApplicationSystemTestCase
  include JukeboxAudio

  setup do
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, locale: "fr")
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

  private

  def open_room
    visit new_user_session_path
    fill_in "user_email", with: "joueur@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("##{JukeboxSender::ELEMENT_ID}", "jukebox")
  end
end
