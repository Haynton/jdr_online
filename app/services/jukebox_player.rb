# What the game master does to the music of the table (« Jukebox »). Only when the track started is kept: each page
# works out where it is in the track (jukebox_controller.js)
class JukeboxPlayer
  class UnknownTrack < StandardError; end
  class UnknownCommand < StandardError; end

  COMMANDS = %w[play pause resume stop loop replay].freeze

  def initialize(game_table, now: Time.current)
    @game_table = game_table
    @now = now
  end

  # track_key: the track to play (play); loop: whether it starts again at its end (loop)
  def call(command, track_key: nil, loop: true)
    raise UnknownCommand, command unless COMMANDS.include?(command)

    # Sent under the lock: a second command waits until the first is drawn, so the last one sent is the last one saved
    @game_table.with_lock do
      @game_table.change_play_state("jukebox") { |state| new_state(command, state, track_key, loop) }
      JukeboxSender.new(@game_table).call
    end
  end

  private

  def new_state(command, state, track_key, loop)
    case command
    when "play" then playing(track_key, state)
    when "pause" then paused(state)
    when "resume" then resumed(state)
    when "stop" then {}
    when "loop" then looping(state, loop)
    when "replay" then playing(state.dig("source", "key"), state)
    end
  end

  def playing(track_key, state)
    raise UnknownTrack, track_key unless JukeboxTracks.find(track_key)

    loop = state.fetch("loop", true)
    { "source" => { "kind" => "library", "key" => track_key }, "started_at" => timestamp(@now),
      "paused_at" => nil, "loop" => loop, "loop_off_at" => (timestamp(@now) unless loop) }
  end

  def paused(state)
    return state if state.empty? || state["paused_at"]

    state.merge("paused_at" => timestamp(@now))
  end

  # The track goes on where it was paused: its start, and the moment its loop was turned off, move on by the pause
  def resumed(state)
    return state unless state["paused_at"]

    time_paused = @now - Time.iso8601(state["paused_at"])
    moved = state.slice("started_at", "loop_off_at").compact
                 .transform_values { |moment| timestamp(Time.iso8601(moment) + time_paused) }
    state.merge(moved, "paused_at" => nil)
  end

  # A loop turned off lets the track end its pass (jukebox_sound.js): the moment says which pass, the pause if paused
  def looping(state, loop)
    return state if state.empty?

    loop_off_at = state["paused_at"] || timestamp(@now)
    state.merge("loop" => loop, "loop_off_at" => (loop_off_at unless loop))
  end

  def timestamp(time)
    time.utc.iso8601(3)
  end
end
