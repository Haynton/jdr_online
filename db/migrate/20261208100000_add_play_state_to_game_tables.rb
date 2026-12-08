# The state of the game in progress, one key per feature (the jukebox first), always written under the lock of the table
class AddPlayStateToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :play_state, :jsonb, default: {}, null: false
  end
end
