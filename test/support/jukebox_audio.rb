# What the system tests of the jukebox read in the page (jukebox_sound.js): its <audio>, where it is, its volume
module JukeboxAudio
  TRACK = JukeboxTracks.find("epic_boss_battle")
  WATCH_AUDIO_SCRIPT = <<~JS.freeze
    window.Audio = class extends window.Audio {
      constructor(...sources) {
        super(...sources)
        window.jukeboxAudio = this
      }
    }
    const createGain = AudioContext.prototype.createGain
    AudioContext.prototype.createGain = function () {
      window.jukeboxGain = createGain.call(this)
      return window.jukeboxGain
    }
  JS

  def watch_audio
    page.execute_script(WATCH_AUDIO_SCRIPT)
  end

  # Before the scripts of the next pages, for a page that makes its <audio> as soon as it opens; until forget_audio
  def watch_audio_from_the_start
    source = "document.addEventListener('DOMContentLoaded', () => { #{WATCH_AUDIO_SCRIPT} })"
    @audio_watch = page.driver.browser.execute_cdp("Page.addScriptToEvaluateOnNewDocument", source:)["identifier"]
  end

  def forget_audio
    return unless @audio_watch

    page.driver.browser.execute_cdp("Page.removeScriptToEvaluateOnNewDocument", identifier: @audio_watch)
  end

  def music_state(started_at:, paused_at: nil, loop: true)
    { url: ActionController::Base.helpers.asset_path(TRACK.file), started_at: started_at.utc.iso8601(3),
      paused_at: paused_at&.utc&.iso8601(3), loop:, server_now: Time.current.utc.iso8601(3) }.as_json
  end

  def audio_position
    page.evaluate_script("window.jukeboxAudio.currentTime")
  end
end
