# What the game master does to the music of the table (« Jukebox »). Only when the track started is kept: each page
# works out where it is in the track (jukebox_controller.js)
class JukeboxPlayer
  class UnknownTrack < StandardError; end
  class UnknownCommand < StandardError; end

  COMMANDS = %w[play pause resume stop loop].freeze

  def initialize(game_table, now: Time.current)
    @game_table = game_table
    @now = now
  end

  # track_key: the track to play (play); loop: whether it starts again at its end (loop)
  def call(command, track_key: nil, loop: true)
    raise UnknownCommand, command unless COMMANDS.include?(command)

    @game_table.with_lock do
      @game_table.update!(jukebox: new_state(command, @game_table.jukebox, track_key, loop))
    end
    JukeboxSender.new(@game_table).call
  end

  private

  def new_state(command, state, track_key, loop)
    case command
    when "play" then playing(track_key, state)
    when "pause" then paused(state)
    when "resume" then resumed(state)
    when "stop" then {}
    when "loop" then looping(state, loop)
    end
  end

  def playing(track_key, state)
    raise UnknownTrack, track_key unless JukeboxTracks.find(track_key)

    { "source" => { "kind" => "library", "key" => track_key }, "started_at" => timestamp(@now),
      "paused_at" => nil, "loop" => state.fetch("loop", true) }
  end

  def paused(state)
    return state if state.empty? || state["paused_at"]

    state.merge("paused_at" => timestamp(@now))
  end

  # The track goes on where it was paused: its start moves on by the time of the pause
  def resumed(state)
    return state unless state["paused_at"]

    time_paused = @now - Time.iso8601(state["paused_at"])
    started_at = Time.iso8601(state["started_at"]) + time_paused
    state.merge("started_at" => timestamp(started_at), "paused_at" => nil)
  end

  def looping(state, loop)
    return state if state.empty?

    state.merge("loop" => loop)
  end

  def timestamp(time)
    time.utc.iso8601(3)
  end
end
