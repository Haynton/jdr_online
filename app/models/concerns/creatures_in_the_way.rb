# A player's token walks through its allies only (the rules: an ally, or a creature at 0 hit points; decision of
# Anthony, 6 December): it goes around the enemies and the NPCs it sees, and stops before one hidden from it, as if it
# bumped into it, without telling where (TokenMovement#walk_for_a_player)
module CreaturesInTheWay
  extend ActiveSupport::Concern

  # The cheapest way to a cell around the creatures seen, cut before the first creature hidden from the players
  def way_around_creatures(cell, next_diagonal_doubled:)
    seen, hidden = cells_of_creatures_in_the_way
    way = game_map.passage(creature_cells: seen).way([column, row], cell, next_diagonal_doubled:)
    way&.take_while { |point| hidden.exclude?(point.cell) }
  end

  private

  # The cells of the enemies and NPCs standing on the map: [those the players see, those hidden from them]
  def cells_of_creatures_in_the_way
    creatures = game_map.board_tokens.where.not(id:).includes(:character)
                        .select { |token| (token.character.monster? || token.character.npc?) && !token.character.down? }
    hidden, seen = creatures.partition(&:hidden)
    [seen, hidden].map { |tokens| tokens.to_set { |token| [token.column, token.row] } }
  end
end
