# Whether the players may type the faces of their dice in the panel « Dés » (the tile « À la main ») instead of the
# server rolling them: off by default, the game master allows it in the settings of the table (section Partie)
class AddManualDiceRollsToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :manual_dice_rolls, :boolean, default: false, null: false
  end
end
