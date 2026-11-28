# Multiclassing (decision of 28 November, SRD 5.2.1: an optional rule, off by default): the game master turns it on for
# a table, and a character keeps the class taken at each level gained in another class than its first one
# ({ "5" => "Magicien" }); a level without an entry is of its first class
class AddMulticlassing < ActiveRecord::Migration[8.1]
  def change
    add_column :game_tables, :multiclassing, :boolean, default: false, null: false
    add_column :characters, :multiclass_levels, :jsonb, default: {}, null: false
  end
end
