# The setting that let the players untick what their options give goes (decision of 28 November): a house rule the
# rules of 2024 do not have, what a class or a background gives stays fixed
class RemovePlayersChangeGivenChoicesFromGameTables < ActiveRecord::Migration[8.1]
  def change
    remove_column :game_tables, :players_change_given_choices, :boolean, default: false, null: false
  end
end
