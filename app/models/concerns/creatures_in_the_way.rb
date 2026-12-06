# A player's token walks through its allies only (the rules: an ally, or a creature at 0 hit points; decision of
# Anthony, 6 December): it goes around the enemies and the NPCs it sees, and stops before one hidden from it, as if it
# bumped into it, without telling where (TokenMovement#walk_for_a_player); the game master is told in his chat
# (creature_bumped_into, GameTables::BoardTokens::MovesController)
module CreaturesInTheWay
  extend ActiveSupport::Concern

  # The hidden creature the last walk stopped before, nil when none stood in its way
  attr_reader :creature_bumped_into

  # The cheapest way to a cell around the creatures seen, cut before the first creature hidden from the players
  def way_around_creatures(cell, next_diagonal_doubled:)
    seen, hidden = creatures_in_the_way
    way = game_map.passage(creature_cells: seen.keys).way([column, row], cell, next_diagonal_doubled:)
    return unless way

    bumped_at = way.index { |point| hidden.key?(point.cell) }
    @creature_bumped_into = bumped_at && hidden[way[bumped_at].cell]
    bumped_at ? way.first(bumped_at) : way
  end

  private

  # The enemies and NPCs standing on the map by their cell: [those the players see, those hidden from them]
  def creatures_in_the_way
    creatures = game_map.board_tokens.where.not(id:).includes(:character)
                        .select { |token| (token.character.monster? || token.character.npc?) && !token.character.down? }
    hidden, seen = creatures.partition(&:hidden)
    [seen, hidden].map { |tokens| tokens.index_by { |token| [token.column, token.row] } }
  end
end
