# A character deleted (an NPC from its panel, a player's character with its player) while it has tokens on the board:
# before they are deleted with it, those in a turn by turn leave it (TurnByTurns::Visibility: the turn passes on if it
# was theirs), then the strips follow. Its conditions in a fight (FighterConditions) come with it.
# A fighter that falls to 0 hit points, or gets some back, however it happened (the quick sheet, an attack, an undo
# from the feed): its token and its portrait in the strip show it at once to everyone (« à terre », Anthony's request
# of 5 December), and a creature moves between its group and « Vaincus » in the panel « Personnages » of the game master
# Out of the fight, it leaves the order of a turn by turn; back on its feet, it joins it again as a reinforcement
module CharacterFighter
  extend ActiveSupport::Concern
  include FighterConditions
  include ConditionSources

  included do
    before_destroy :leave_the_board, prepend: true
    after_destroy_commit :send_the_combat_strips, if: :was_on_the_board?
    before_update :note_a_fall, if: :sheet_changed?
    after_update_commit :send_the_fall, if: :fall_changed?
  end

  # A creature at 0 hit points, a player's character dead after its death saving throws
  def out_of_the_fight?
    out_of_the_fight_by?(sheet)
  end

  # At 0 hit points: a player's character is dying, a creature defeated
  def down?
    down_by?(sheet)
  end

  # A creature of the game master at 0 hit points (decision of Anthony, 5 December): its sheet is kept, put apart
  # under « Vaincus » until the game master deletes it or gives it hit points back. A player's character at 0 is
  # dying, never defeated
  def defeated?
    !pc? && down?
  end

  private

  def down_by?(sheet_values)
    field = hit_points_field
    points = field && sheet_values.to_h[field["key"]]
    points.is_a?(Hash) && points["max"].to_i.positive? && points["current"].to_i.zero?
  end

  def leave_the_board
    @was_on_the_board = board_tokens.any? { |token| token.game_map_id == game_table.board_game_map_id }
    TurnByTurns::Visibility.leave_all(board_tokens.to_a)
  end

  def out_of_the_fight_by?(sheet_values)
    pc? ? dead_by?(sheet_values) : down_by?(sheet_values)
  end

  def note_a_fall
    @order_left_or_joined = out_of_the_fight_by?(sheet) != out_of_the_fight_by?(sheet_was)
    @fall_changed = @order_left_or_joined || down_by?(sheet) != down_by?(sheet_was)
  end

  def fall_changed?
    @fall_changed == true
  end

  # Its tokens and the strips through PlacedOnMaps#send_new_look_to_players (nothing when it is off the board)
  def send_the_fall
    @fall_changed = false
    follow_the_order if @order_left_or_joined
    NpcListSender.new(game_table).call unless pc?
    send_new_look_to_players
  end

  def follow_the_order
    @order_left_or_joined = false
    tokens = board_tokens.where(game_map_id: game_table.board_game_map_id).to_a
    return TurnByTurns::Visibility.leave_all(tokens) if out_of_the_fight?

    tokens.each { |token| TurnByTurns::Visibility.new(token).rejoin }
  end

  def was_on_the_board?
    @was_on_the_board == true
  end

  def send_the_combat_strips
    table = GameTable.find_by(id: game_table_id)
    TurnByTurns::StripSender.new(table).after_board_change if table
  end
end
