# The stream of one user, heard by every page of theirs (shared/_personal_stream, in each layout): what changes for
# them elsewhere shows without reloading (Anthony's reports of 30 November). Never a text: each message names a path,
# and the page reloads what it shows from the server, in its own language. Our own turbo stream actions
# (app/javascript/personal_stream_actions.js)
class PersonalStream
  NAME = :personal

  class << self
    # The bell loads again (NotificationsBell)
    def load_frame(user, frame_id, path)
      broadcast(user, :load_frame, target: frame_id, attributes: { src: path })
    end

    # Removed from a table, or the table deleted: its pages are left for "My tables"; "My tables" refreshes
    def table_left(user, game_table)
      broadcast(user, :table_left, attributes: table_attributes(game_table))
    end

    # Someone joined, left or answered an invitation: "My tables" and the pages of the table that refresh by morphing
    # follow, and the section Players of the settings of the table, open in its window
    def table_changed(user, game_table)
      broadcast(user, :table_changed, attributes: table_attributes(game_table))
    end

    # A page of theirs shows something that changed (their friends): reloaded where it is open, page or window
    def page_changed(user, path)
      broadcast(user, :page_changed, attributes: { path: })
    end

    private

    def broadcast(user, action, target: nil, attributes: {})
      Turbo::StreamsChannel.broadcast_action_to(user, NAME, action:, target:, attributes:)
    end

    # The pages of the table (its game room, its settings...) and "My tables", where they are left for
    def table_attributes(game_table)
      { "table-path" => paths.game_table_path(game_table.id), "fallback-path" => paths.game_tables_path }
    end

    def paths
      Rails.application.routes.url_helpers
    end
  end
end
