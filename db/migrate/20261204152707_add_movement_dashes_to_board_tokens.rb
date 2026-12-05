class AddMovementDashesToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :movement_dashes, :integer, default: 0, null: false
  end
end
