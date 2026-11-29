# The tokens of the board placed or taken away in the map editor of the game room (decision of 29 November: the
# non-player characters, the enemies and the player characters are put from the editor too, saved at « Terminer » with
# the drawing). added: [{ "character_id", "column", "row" }], each hidden from the players at first like a token put
# from its panel (BoardToken.hidden_at_first?), one a cell (BoardToken#save_on_its_cell); removed: ids of tokens of the
# map. Gives the characters whose tokens changed, or nil when one could not be put (the caller rolls back)
class BoardTokensEditor
  def initialize(game_table, board_map)
    @game_table = game_table
    @board_map = board_map
  end

  def call(added:, removed:)
    taken_away = @board_map.board_tokens.where(id: Array(removed)).includes(:character).destroy_all
    put = Array(added).map { |token| put_token(token) }
    return nil if put.include?(nil)

    (taken_away + put).map(&:character).uniq
  end

  private

  def put_token(token)
    character = @game_table.characters.placeable_on_the_board.find_by(id: token["character_id"])
    return nil unless character

    placed = @board_map.board_tokens.build(character:, column: token["column"], row: token["row"],
                                           hidden: BoardToken.hidden_at_first?(character))
    placed.save_on_its_cell ? placed : nil
  end
end
