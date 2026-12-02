# A grid made smaller (from « Préparer ma campagne »): the tokens left outside it are deleted, those of a turn by turn
# leaving it first (TurnByTurns::Visibility: the turn passes on if it was theirs), and every page follows
class BoardTokensOutsideTheGrid
  def initialize(game_map)
    @game_map = game_map
    @game_table = game_map.game_table
  end

  def call
    outside = outside_tokens.includes(:character).to_a
    return if outside.empty?

    TurnByTurns::Visibility.leave_all(outside)
    outside_tokens.delete_all
    return unless on_the_board?

    BoardTokensSender.new(@game_table).call(outside.map(&:character).uniq)
    TurnByTurns::StripSender.new(@game_table).after_board_change
  end

  private

  def outside_tokens
    tokens = @game_map.board_tokens
    tokens.where(column: @game_map.columns..).or(tokens.where(row: @game_map.rows..))
  end

  def on_the_board?
    @game_table.board_game_map_id == @game_map.id
  end
end
