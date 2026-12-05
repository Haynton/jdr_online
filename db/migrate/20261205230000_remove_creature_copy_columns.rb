# One creature, one sheet (docs/fiches-creatures.md, step 6): what a token kept of its creature (its name, its sheet,
# its conditions), the letters counted for the whole map and the setting « copy or one of a kind » are read by nothing
# since GiveEachCreatureItsOwnSheet: the name, the sheet and the conditions live on the character, the letters are
# counted by name (game_maps.token_counters). Reversible: the columns come back empty
class RemoveCreatureCopyColumns < ActiveRecord::Migration[8.1]
  def change
    remove_column :board_tokens, :name, :string, limit: 60
    remove_column :board_tokens, :sheet, :jsonb, default: {}, null: false
    remove_column :board_tokens, :conditions, :string, default: [], null: false, array: true
    remove_column :game_maps, :tokens_placed, :integer, default: 0, null: false
    remove_column :characters, :one_of_a_kind, :boolean, default: false, null: false
  end
end
