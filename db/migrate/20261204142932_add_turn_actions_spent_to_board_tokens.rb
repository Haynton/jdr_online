class AddTurnActionsSpentToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :turn_actions_spent, :string, array: true, default: [], null: false
  end
end
