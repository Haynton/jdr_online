# Whether the players see the map of the board. A new map drawn in the map editor of the room stays hidden from them
# until the game master clicks « Terminer » (Anthony's decision of 30 November): they keep the message of an empty board
class AddBoardMapShownToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :board_map_shown, :boolean, default: true, null: false
  end
end
