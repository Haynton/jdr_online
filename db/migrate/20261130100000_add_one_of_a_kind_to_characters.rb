class AddOneOfAKindToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :one_of_a_kind, :boolean, default: false, null: false
  end
end
