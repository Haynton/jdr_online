# A character deleted (an NPC from its panel, a player's character with its player) while it has tokens on the board:
# before they are deleted with it, those in a turn by turn leave it (TurnByTurns::Visibility: the turn passes on if it
# was theirs), then the strips follow. Its conditions in a fight (FighterConditions) come with it
module CharacterFighter
  extend ActiveSupport::Concern
  include FighterConditions

  included do
    before_destroy :leave_the_board, prepend: true
    after_destroy_commit :send_the_combat_strips, if: :was_on_the_board?
  end

  private

  def leave_the_board
    @was_on_the_board = board_tokens.any? { |token| token.game_map_id == game_table.board_game_map_id }
    TurnByTurns::Visibility.leave_all(board_tokens.to_a)
  end

  def was_on_the_board?
    @was_on_the_board == true
  end

  def send_the_combat_strips
    table = GameTable.find_by(id: game_table_id)
    TurnByTurns::StripSender.new(table).after_board_change if table
  end
end
