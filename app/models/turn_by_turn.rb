class TurnByTurn < ApplicationRecord
  belongs_to :game_table
  belongs_to :current_board_token, class_name: "BoardToken", optional: true

  enum :status, {
    preparing: "preparing",
    running: "running"
  }

  validates :with_initiative, inclusion: { in: [true, false] }
  validates :round, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :game_table_id, uniqueness: true
  validate :current_token_on_the_board

  after_destroy :clear_the_order

  private

  def clear_the_order
    BoardToken.joins(:game_map).where(game_maps: { game_table_id: })
              .update_all(initiative: nil, turn_position: nil)
  end

  def current_token_on_the_board
    return unless current_board_token
    return if current_board_token.game_map_id == game_table&.board_game_map_id

    errors.add(:current_board_token, :not_on_the_board)
  end
end
