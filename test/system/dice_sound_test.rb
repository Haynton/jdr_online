require "application_system_test_case"

# dice_sound.js: once the page is touched, each die that lands starts a sound; a recording that could not be loaded is
# asked again at the next roll, instead of leaving the dice silent until the page is reloaded
class DiceSoundTest < ApplicationSystemTestCase
  setup do
    visit new_user_session_path
    find("h1").click
    page.execute_script(<<~JS)
      window.diceSoundsStarted = 0
      window.diceSoundLoads = 0
      const start = AudioBufferSourceNode.prototype.start
      AudioBufferSourceNode.prototype.start = function (...times) {
        window.diceSoundsStarted += 1
        return start.apply(this, times)
      }
      const fetchSound = window.fetch
      window.fetch = (...request) => {
        window.diceSoundLoads += 1
        return fetchSound(...request)
      }
    JS
  end

  test "each die that lands starts a sound" do
    play_dice(sound_url, 2)

    assert_equal 2, page.evaluate_script("window.diceSoundsStarted")
  end

  test "a recording that could not be loaded is asked again at the next roll" do
    2.times { play_dice("/missing_dice_sound.m4a", 1) }

    assert_equal 2, page.evaluate_script("window.diceSoundLoads")
    assert_equal 0, page.evaluate_script("window.diceSoundsStarted")
  end

  private

  def sound_url
    ActionController::Base.helpers.asset_path(DiceRollCardsHelper::SOUND)
  end

  def play_dice(url, count)
    page.evaluate_async_script(<<~JS, url, count)
      const [url, count, done] = arguments
      import("dice_sound").then(({ playDiceLandings }) => {
        playDiceLandings(url, Array.from({ length: count }, () => ({ after: 0 }))).then(() => done())
      })
    JS
  end
end
