class CreateTurnByTurns < ActiveRecord::Migration[8.1]
  def change
    create_turn_by_turns
    add_column :board_tokens, :initiative, :integer
    add_column :board_tokens, :turn_position, :integer
  end

  private

  def create_turn_by_turns
    create_table :turn_by_turns do |t|
      t.references :game_table, null: false, index: { unique: true }, foreign_key: { on_delete: :cascade }
      t.string :status, null: false, default: "preparing"
      t.boolean :with_initiative, null: false, default: false
      t.integer :round, null: false, default: 1
      t.references :current_board_token, foreign_key: { to_table: :board_tokens, on_delete: :nullify }
      t.timestamps

      t.check_constraint "status IN ('preparing', 'running')", name: "turn_by_turns_status_check"
      t.check_constraint "round >= 1", name: "turn_by_turns_round_check"
    end
  end
end
