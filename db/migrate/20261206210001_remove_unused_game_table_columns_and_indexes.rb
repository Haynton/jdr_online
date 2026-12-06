# Left from the first plan (a game mode, the ambient music), never read;
# each index repeats the first column of another index of its table
class RemoveUnusedGameTableColumnsAndIndexes < ActiveRecord::Migration[8.1]
  def change
    remove_column :game_tables, :mode, :string
    remove_column :game_tables, :track_started_at, :datetime

    remove_index :characters, :game_table_id, name: "index_characters_on_game_table_id"
    remove_index :participations, :user_id, name: "index_participations_on_user_id"
  end
end
