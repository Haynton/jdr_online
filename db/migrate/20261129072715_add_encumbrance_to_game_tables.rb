# The game master chooses whether the weight carried counts (decision of 29 November): off by default, as in the SRD
# 5.2.1, where the weight is not counted as a rule
class AddEncumbranceToGameTables < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :encumbrance, :boolean, default: false, null: false
  end
end
