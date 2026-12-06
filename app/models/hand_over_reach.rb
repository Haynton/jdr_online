# Who a player's character may hand coins or an item to (decision of Anthony, 6 December): a character with a token on
# the board one cell around its own, diagonals included (within reach of a hand: the SRD gives no other distance),
# shown to the players and without a condition that hides it (unseen: invisible); nobody while its own token is not
# on the board. The drafts and the defeated never receive anything
class HandOverReach
  def initialize(giver)
    @giver = giver
    @game_table = giver.game_table
  end

  def characters
    @characters ||= tokens_around.map(&:character).uniq.reject { |character| character.draft? || character.defeated? }
  end

  def includes?(character_id)
    characters.any? { |character| character.id == character_id.to_i }
  end

  private

  def tokens_around
    own = @game_table.board_game_map&.board_tokens&.find_by(character: @giver)
    return [] unless own

    own.game_map.board_tokens.includes(:character).where(hidden: false).where.not(character: @giver)
       .select { |token| next_to?(own, token) && seen?(token) }
  end

  def next_to?(own, token)
    (own.column - token.column).abs <= 1 && (own.row - token.row).abs <= 1
  end

  def seen?(token)
    !token.conditions_holder.conditions.intersect?(unseen_conditions)
  end

  def unseen_conditions
    @unseen_conditions ||= @game_table.conditions.select { |condition| condition["unseen"] }.pluck("key")
  end
end
