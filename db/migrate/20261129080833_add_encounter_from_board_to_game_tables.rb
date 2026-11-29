# The panel « Rencontre » counts the enemies placed on the board by itself (decision of 29 November): on by default,
# the game master may turn it off at the step Settings and add the creatures by hand, as before
class AddEncounterFromBoardToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :encounter_from_board, :boolean, default: true, null: false
  end
end
