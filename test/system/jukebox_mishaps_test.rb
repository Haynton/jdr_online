require "application_system_test_case"

# jukebox_sound.js when things go wrong: tracks changed while one plays or faster than they load, a volume kept that
# cannot be read, a track that cannot be loaded
class JukeboxMishapsTest < ApplicationSystemTestCase
  include JukeboxAudio

  test "two tracks chosen quickly: the second one plays" do
    open_page_with_audio_watched
    first = music_state(started_at: 1.second.ago)
    page.evaluate_async_script(<<~JS, first, first.merge("url" => other_track))
      const [first, second, done] = arguments
      import("jukebox_sound").then(({ noteServerTime, playMusic }) => {
        noteServerTime(first.server_now)
        Promise.all([playMusic(first), playMusic(second)]).then(() => done())
      })
    JS

    assert_operator page.evaluate_script("window.jukeboxAudio.duration"), :<, 10
    assert_not page.evaluate_script("window.jukeboxAudio.paused")
  end

  test "another track: the one playing fades out before the new one fades in" do
    open_page_with_audio_watched
    first = music_state(started_at: 1.second.ago)
    play_music(started_seconds_ago: 1)
    sleep 0.6

    lowest_volume = page.evaluate_async_script(<<~JS, first.merge("url" => other_track))
      const [second, done] = arguments
      const volumes = []
      const watch = setInterval(() => volumes.push(window.jukeboxGain.gain.value), 20)
      import("jukebox_sound").then(({ playMusic }) => playMusic(second)).then(() => {
        clearInterval(watch)
        done(Math.min(...volumes))
      })
    JS

    assert_operator lowest_volume, :<, 0.1
  end

  test "a volume kept that is not a number plays at the volume by default" do
    open_page_with_audio_watched
    page.execute_script("localStorage.setItem('game_room_music_volume', 'loud')")

    play_music(started_seconds_ago: 1)

    page.document.synchronize do
      raise Capybara::ExpectationNotMet unless page.evaluate_script("window.jukeboxGain.gain.value") > 0.5
    end
  end

  test "a track that cannot be loaded leaves no error behind" do
    open_page_with_audio_watched
    page.execute_script(<<~JS, music_state(started_at: 1.second.ago).merge("url" => "/missing_music.m4a").to_json)
      window.pageErrors = []
      window.addEventListener("unhandledrejection", (event) => window.pageErrors.push(String(event.reason)))
      const element = Object.assign(document.createElement("div"), { id: "#{JukeboxSender::ELEMENT_ID}" })
      element.dataset.controller = "jukebox"
      element.dataset.jukeboxStateValue = arguments[0]
      document.body.append(element)
    JS
    sleep 1

    assert_empty page.evaluate_script("window.pageErrors")
  end

  private

  def other_track
    ActionController::Base.helpers.asset_path(DiceRollCardsHelper::SOUND)
  end
end
