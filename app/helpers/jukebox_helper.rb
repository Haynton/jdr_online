# What a page of the game room needs to play the music of its table (jukebox_controller.js), with the time of the
# server, which each page sets its own clock by
module JukeboxHelper
  PRESSED_BUTTON_CLASSES = "aria-pressed:border-chosen-line aria-pressed:bg-primary-soft " \
                           "aria-pressed:text-primary-soft-ink".freeze
  COMMAND_ICONS = { "pause" => "shared/icons/pause", "resume" => "shared/icons/play", "stop" => "shared/icons/square",
                    "loop" => "shared/icons/repeat", "replay" => "shared/icons/rotate_ccw" }.freeze

  def jukebox_page_state(game_table)
    server_now = { "server_now" => Time.current.utc.iso8601(3) }
    track = JukeboxTracks.from(game_table.jukebox_state["source"])
    return server_now unless track

    game_table.jukebox_state.slice("started_at", "paused_at", "loop", "loop_off_at")
              .merge("url" => asset_path(track.file)).merge(server_now)
  end

  def jukebox_version(game_table)
    game_table.jukebox_state["version"]
  end

  def jukebox_track_name(track)
    t("jukebox.moods.#{track.mood}")
  end

  def jukebox_playing_track(game_table)
    JukeboxTracks.from(game_table.jukebox_state["source"])
  end

  def jukebox_paused?(game_table)
    game_table.jukebox_state["paused_at"].present?
  end

  def jukebox_looping?(game_table)
    game_table.jukebox_state["loop"] == true
  end

  # « Epic Boss Battle » · Juhani Junkala, with only what the track says of itself
  def jukebox_track_credit(track)
    title = t("game_rooms.panels.jukebox_now_playing.quoted_title", title: track.title) if track.title.present?
    [title, track.author.presence].compact.join(" · ").presence
  end

  # A button of « En cours »: its icon only, named for screen readers and on hover; pressed: a button that toggles
  def jukebox_command_button(game_table, command, params: {}, pressed: nil, form_class: nil)
    label = t("game_rooms.panels.jukebox_now_playing.#{command}")
    classes = button_classes(:secondary, size: :compact_icon)
    classes = "#{classes} #{PRESSED_BUTTON_CLASSES}" unless pressed.nil?
    button_to game_table_jukebox_path(game_table), method: :patch, params: { command:, **params }, class: classes,
                                                   form_class:, title: label, aria: { label:, pressed: } do
      render COMMAND_ICONS.fetch(command), css_class: "size-4"
    end
  end
end
