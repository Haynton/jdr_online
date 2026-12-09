class AddOwnDifficultyToRollRequestAnswers < ActiveRecord::Migration[8.1]
  def change
    add_column :roll_request_answers, :difficulty, :integer
    add_column :roll_request_answers, :mode_key, :string
  end
end
