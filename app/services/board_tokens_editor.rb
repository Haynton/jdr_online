# The tokens of the board placed, moved or taken away in the map editor of the game room (decision of 29 November:
# the non-player characters, the enemies and the player characters are put from the editor too, saved at « Terminer »
# with the drawing). added: [{ "character_id", "column", "row" }], each hidden from the players at first like a token
# put from its panel (BoardToken.hidden_at_first?), one a cell (BoardToken#save_on_its_cell); moved: [{ "id",
# "column", "row" }], tokens shifted with the drawing when the grid grows on every side, or dragged; shown: [{ "id",
# "hidden" }], tokens hidden from the players or shown (the numbering of BoardToken follows); removed: ids of tokens of
# the map. Gives the characters whose tokens changed, or nil when one could not be put (the caller rolls back)
class BoardTokensEditor
  # Moved tokens go through cells no token can stand on first: they may take each other's cells (one a cell)
  AWAY = 1000

  def initialize(game_table, board_map)
    @game_table = game_table
    @board_map = board_map
  end

  def call(added: [], removed: [], moved: [], shown: [])
    taken_away = @board_map.board_tokens.where(id: Array(removed)).includes(:character).destroy_all
    shifted = move_tokens(Array(moved))
    seen = Array(shown).map { |token| show_token(token) }
    put = Array(added).map { |token| put_token(token) }
    return nil if (seen + put).include?(nil)

    (taken_away + shifted + seen + put).map(&:character).uniq
  rescue ActiveRecord::RecordNotUnique
    # A cell taken meanwhile (a player moved a token onto it): refused like a token that could not be put
    nil
  end

  private

  def move_tokens(moved)
    tokens = @board_map.board_tokens.where(id: moved.pluck("id")).includes(:character).index_by(&:id)
    tokens.each_value { |token| token.update_columns(column: token.column + AWAY) }
    moved.filter_map do |move|
      token = tokens[move["id"]]
      token&.tap { token.update_columns(column: Integer(move["column"]), row: Integer(move["row"])) }
    end
  end

  def show_token(change)
    token = @board_map.board_tokens.find_by(id: change["id"])
    token if token&.update(hidden: change["hidden"] == true)
  end

  def put_token(token)
    character = @game_table.characters.placeable_on_the_board.find_by(id: token["character_id"])
    return nil unless character

    placed = @board_map.board_tokens.build(character:, column: token["column"], row: token["row"],
                                           hidden: BoardToken.hidden_at_first?(character))
    placed.save_on_its_cell ? placed : nil
  end
end
