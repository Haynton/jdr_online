class AddOriginCharacterToRollRequests < ActiveRecord::Migration[8.1]
  def change
    add_reference :roll_requests, :origin_character, foreign_key: { to_table: :characters, on_delete: :nullify }
  end
end
