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

  def music_state(started_at:, paused_at: nil, loop: true)
    { url: ActionController::Base.helpers.asset_path(TRACK.file), started_at: started_at.utc.iso8601(3),
      paused_at: paused_at&.utc&.iso8601(3), loop:, server_now: Time.current.utc.iso8601(3) }.as_json
  end

  def audio_position
    page.evaluate_script("window.jukeboxAudio.currentTime")
  end
end
