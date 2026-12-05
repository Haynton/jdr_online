# A roll asked by the game master from the game room (RollRequests::Sender): what to roll, and one answer per player
# asked, filled when the server rolls for them, (decision of 4 December: two tables, read again after a reload)
class CreateRollRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :roll_requests do |t|
      t.references :game_table, null: false, foreign_key: true
      t.string :field_key
      t.integer :sides, null: false
      t.integer :count, null: false, default: 1
      t.integer :bonus, null: false, default: 0
      t.string :mode_key
      t.integer :difficulty
      t.string :result_seen_by, null: false, default: "table"
      # Closed by the game master: the windows of the players who have not rolled close
      t.datetime :closed_at
      t.timestamps
    end
    add_check_constraint :roll_requests, "result_seen_by IN ('table', 'roller', 'game_master')",
                         name: "roll_requests_result_seen_by_check"

    create_table :roll_request_answers do |t|
      t.references :roll_request, null: false, foreign_key: true, index: false
      t.references :participation, null: false, foreign_key: true
      t.integer :total
      t.string :notation
      t.jsonb :dice, null: false, default: []
      t.datetime :rolled_at
      t.timestamps
    end
    add_index :roll_request_answers, %i[roll_request_id participation_id], unique: true
  end
end
