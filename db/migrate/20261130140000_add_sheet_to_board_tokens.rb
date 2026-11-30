class AddSheetToBoardTokens < ActiveRecord::Migration[8.1]
  def up
    add_column :board_tokens, :sheet, :jsonb, default: {}, null: false
    execute <<~SQL.squish
      UPDATE board_tokens SET sheet = characters.sheet
      FROM characters WHERE characters.id = board_tokens.character_id
    SQL
  end

  def down
    remove_column :board_tokens, :sheet
  end
end
