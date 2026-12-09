# The actions of the turn a fighter gains on this turn (Action Surge, Haste): one key each time, counted with
# turn_actions_spent, emptied when its turn starts again
class AddExtraTurnActionsToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :extra_turn_actions, :string, array: true, default: [], null: false
  end
end
