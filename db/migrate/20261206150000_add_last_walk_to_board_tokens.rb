# The last walk of a player's token, cells and cost as the server counted them: the game master sees where it came
# from until its next move, even after a reload
class AddLastWalkToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :last_walk, :jsonb
  end
end
