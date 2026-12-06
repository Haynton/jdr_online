# A roll asked by the game master may name creatures of the board too (Anthony, 6 December: the saving throws of the
# enemies caught in a spell): an answer is a player's or a creature's, never both
class LetCreaturesAnswerRollRequests < ActiveRecord::Migration[8.1]
  def change
    change_column_null :roll_request_answers, :participation_id, true
    add_reference :roll_request_answers, :character, foreign_key: { on_delete: :cascade }
    add_index :roll_request_answers, %i[roll_request_id character_id], unique: true
    add_check_constraint :roll_request_answers, "num_nonnulls(participation_id, character_id) = 1",
                         name: "roll_request_answers_one_roller"
  end
end
