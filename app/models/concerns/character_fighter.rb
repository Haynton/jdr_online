# A character deleted (an NPC from its panel, a player's character with its player) while it has tokens on the board:
# before they are deleted with it, those in a turn by turn leave it (TurnByTurns::Visibility: the turn passes on if it
# was theirs), then the strips follow. Its conditions in a fight (FighterConditions) come with it.
# A creature that falls to 0 hit points, or gets some back, moves between its group and « Vaincus » in the panel
# « Jetons » of the game master, however it happened (the quick sheet, an attack, an undo from the feed)
module CharacterFighter
  extend ActiveSupport::Concern
  include FighterConditions

  included do
    before_destroy :leave_the_board, prepend: true
    after_destroy_commit :send_the_combat_strips, if: :was_on_the_board?
    before_update :note_a_defeat_changed, unless: :pc?
    after_update_commit :send_the_npc_list, if: :defeat_changed?
  end

  # A creature of the game master at 0 hit points (decision of Anthony, 5 December): its sheet is kept, put apart
  # under « Vaincus » until the game master deletes it or gives it hit points back. A player's character at 0 is
  # dying, never defeated
  def defeated?
    defeated_by?(sheet)
  end

  private

  def defeated_by?(sheet_values)
    field = hit_points_field
    points = field && sheet_values.to_h[field["key"]]
    !pc? && points.is_a?(Hash) && points["max"].to_i.positive? && points["current"].to_i.zero?
  end

  def leave_the_board
    @was_on_the_board = board_tokens.any? { |token| token.game_map_id == game_table.board_game_map_id }
    TurnByTurns::Visibility.leave_all(board_tokens.to_a)
  end

  def note_a_defeat_changed
    @defeat_changed = sheet_changed? && defeated_by?(sheet) != defeated_by?(sheet_was)
  end

  def defeat_changed?
    @defeat_changed == true
  end

  def send_the_npc_list
    @defeat_changed = false
    NpcListSender.new(game_table).call
  end

  def was_on_the_board?
    @was_on_the_board == true
  end

  def send_the_combat_strips
    table = GameTable.find_by(id: game_table_id)
    TurnByTurns::StripSender.new(table).after_board_change if table
  end
end
