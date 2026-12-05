# The attacks a creature made on its turn (decision of Anthony, 5 December: « Attaques multiples » counted, the first
# spends its action), back to 0 when its turn starts again, like its moves (TurnByTurn)
class AddAttacksMadeToBoardTokens < ActiveRecord::Migration[8.1]
  def change
    add_column :board_tokens, :attacks_made, :integer, default: 0, null: false
  end
end
