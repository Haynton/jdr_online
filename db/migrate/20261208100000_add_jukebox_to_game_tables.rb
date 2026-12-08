# The music the game master plays to the table: its track, when it started, its pause, its loop (JukeboxPlayer)
class AddJukeboxToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :jukebox, :jsonb, default: {}, null: false
  end
end
