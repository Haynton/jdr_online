# What a page of the game room needs to play the music of its table (jukebox_controller.js), with the time of the
# server, which each page sets its own clock by
module JukeboxHelper
  def jukebox_page_state(game_table)
    server_now = { "server_now" => Time.current.utc.iso8601(3) }
    track = JukeboxTracks.from(game_table.jukebox["source"])
    return server_now unless track

    game_table.jukebox.slice("started_at", "paused_at", "loop")
              .merge("url" => asset_path(track.file)).merge(server_now)
  end
end
