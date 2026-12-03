class AddMovementToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :movement_spent, :integer, default: 0, null: false
    add_column :board_tokens, :next_diagonal_doubled, :boolean, default: false, null: false
    add_check_constraint :board_tokens, "movement_spent >= 0", name: "board_tokens_movement_spent_check"
  end
end
