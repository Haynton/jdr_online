class AddStanceToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :stance, :string
  end
end
