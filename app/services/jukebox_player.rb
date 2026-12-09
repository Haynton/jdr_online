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

    @game_table.change_play_state("jukebox") { |state| numbered(new_state(command, state, track_key, loop), state) }
    JukeboxSender.new(@game_table).call
  end

  private

  # Each change takes the next number: a page drops a state older than the one it shows (a message arrived late)
  def numbered(changed, state)
    changed.merge("version" => state.fetch("version", 0) + 1)
  end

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
    return state if state["source"].nil? || state["paused_at"]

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
    return state unless state["source"]

    loop_off_at = state["paused_at"] || timestamp(@now)
    state.merge("loop" => loop, "loop_off_at" => (loop_off_at unless loop))
  end

  def timestamp(time)
    time.utc.iso8601(3)
  end
end
