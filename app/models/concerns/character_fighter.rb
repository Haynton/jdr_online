# A character deleted (an NPC from its panel, a player's character with its player) while its tokens fight: before
# they are deleted with it, each leaves the turn by turn (TurnByTurns::Visibility: the turn passes on if it was its),
# then every strip follows
module CharacterFighter
  extend ActiveSupport::Concern

  included do
    before_destroy :leave_the_turn_by_turn, prepend: true
    after_destroy_commit :send_the_combat_strips, if: :left_the_turn_by_turn?
  end

  private

  def leave_the_turn_by_turn
    @left_the_turn_by_turn = TurnByTurns::Visibility.leave_all(board_tokens.to_a).any?
  end

  def left_the_turn_by_turn?
    @left_the_turn_by_turn == true
  end

  def send_the_combat_strips
    table = GameTable.find_by(id: game_table_id)
    TurnByTurns::StripSender.new(table).to_everyone if table&.turn_by_turn
  end
end
