# The conditions of a fighter of the game room (decision of Anthony, 2 December: saved, like its hit points), the keys
# of the conditions of the template (« blinded », « prone »): on the character of a player and of an NPC one of a kind,
# on the token of a copy (TokenHitPoints: where its hit points are)
class AddConditionsToFighters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :conditions, :string, array: true, default: [], null: false
    add_column :board_tokens, :conditions, :string, array: true, default: [], null: false
  end
end
