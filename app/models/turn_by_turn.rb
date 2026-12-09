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

  after_save :start_the_turn_of_the_current_fighter, if: :new_turn_started?
  after_destroy :clear_the_order

  private

  # Its moves and its actions start again from nothing (TokenMovement, TokenTurnActions), the trail of its last walk
  # forgotten (BoardToken#last_walk): another fighter's turn, or
  # the same one alone in the order at a new round
  def new_turn_started?
    saved_change_to_current_board_token_id? || saved_change_to_round?
  end

  def start_the_turn_of_the_current_fighter
    BoardToken.where(id: current_board_token_id)
              .update_all(movement_spent: 0, movement_dashes: 0, next_diagonal_doubled: false, turn_actions_spent: [],
                          extra_turn_actions: [], attacks_made: 0, last_walk: nil)
  end

  def clear_the_order
    BoardToken.joins(:game_map).where(game_maps: { game_table_id: })
              .update_all(initiative: nil, turn_position: nil, movement_spent: 0, movement_dashes: 0,
                          next_diagonal_doubled: false, turn_actions_spent: [], extra_turn_actions: [],
                          attacks_made: 0)
  end

  def current_token_on_the_board
    return unless current_board_token
    return if current_board_token.game_map_id == game_table&.board_game_map_id

    errors.add(:current_board_token, :not_on_the_board)
  end
end
