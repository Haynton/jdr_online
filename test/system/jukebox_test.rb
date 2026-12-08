require "application_system_test_case"

# jukebox_sound.js: each page plays the music of the table where it is on the server, whatever the clock of the device
class JukeboxTest < ApplicationSystemTestCase
  include JukeboxAudio

  test "a track that started 30 s ago on the server starts 30 s in" do
    open_page_with_audio_watched

    play_music(started_seconds_ago: 30)

    assert_in_delta 30, audio_position, 1.5
  end

  test "a device whose clock is an hour late, and an old message caught up, still find the right place" do
    open_page_with_audio_watched
    server_now = 1.hour.from_now
    page.evaluate_async_script(<<~JS, server_now.utc.iso8601(3), (server_now - 10.minutes).utc.iso8601(3))
      const [serverNow, oldServerNow, done] = arguments
      import("jukebox_sound").then(({ noteServerTime }) => {
        noteServerTime(serverNow)
        noteServerTime(oldServerNow)
        done()
      })
    JS

    play_music(started_at: server_now - 30.seconds)

    assert_in_delta 30, audio_position, 1.5
  end

  test "the same state received again while the sound wakes up, as when a page catches up, still fades it in" do
    open_page_with_audio_watched
    state = music_state(started_at: 30.seconds.ago)

    page.evaluate_async_script(<<~JS, state)
      const [state, done] = arguments
      import("jukebox_sound").then(({ noteServerTime, playMusic }) => {
        noteServerTime(state.server_now)
        const first = playMusic(state)
        const again = new Promise((resolve) => {
          window.jukeboxAudio.addEventListener("playing", () => resolve(playMusic(state)), { once: true })
        })
        Promise.all([first, again]).then(() => setTimeout(done, 2500))
      })
    JS

    assert_in_delta 0.6, page.evaluate_script("window.jukeboxGain.gain.value"), 0.05
  end

  test "a paused track waits where the game master paused it" do
    open_page_with_audio_watched
    started_at = 5.minutes.ago

    play_music(started_at:, paused_at: started_at + 20.seconds)

    assert page.evaluate_script("window.jukeboxAudio.paused")
    page.document.synchronize { raise Capybara::ExpectationNotMet unless (audio_position - 20).abs < 0.5 }
  end

  test "the timer of the music says where the track is, and holds still while it is paused" do
    open_page_with_audio_watched
    started_at = 5.minutes.ago

    play_music(started_seconds_ago: 30)
    elapsed, duration = music_time
    assert_in_delta 30, elapsed, 1
    assert_in_delta 123, duration, 1

    play_music(started_at:, paused_at: started_at + 20.seconds)
    assert_in_delta 20, music_time.first, 0.1
  end

  test "a track that does not loop and has ended stays silent" do
    open_page_with_audio_watched

    play_music(started_seconds_ago: 600, loop: false)

    assert page.evaluate_script("window.jukeboxAudio.paused")
    assert_in_delta 0, audio_position, 0.1
  end

  private

  def open_page_with_audio_watched
    visit new_user_session_path
    find("h1").click
    watch_audio
  end

  def music_time
    page.evaluate_async_script(<<~JS).values_at("elapsed", "duration")
      const [done] = arguments
      import("jukebox_sound").then(({ musicTime }) => done(musicTime()))
    JS
  end

  def play_music(started_at: nil, started_seconds_ago: nil, paused_at: nil, loop: true)
    state = music_state(started_at: started_at || started_seconds_ago.seconds.ago, paused_at:, loop:)
    page.evaluate_async_script(<<~JS, state)
      const [state, done] = arguments
      import("jukebox_sound").then(({ noteServerTime, playMusic }) => {
        noteServerTime(state.server_now)
        playMusic(state).then(() => done())
      })
    JS
  end
end
