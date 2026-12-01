# The tokens of the board placed, moved or taken away in the map editor of the game room (decision of 29 November:
# the non-player characters, the enemies and the player characters are put from the editor too, saved at « Terminer »
# with the drawing). added: [{ "character_id", "column", "row" }], each hidden from the players at first like a token
# put from its panel (BoardToken.hidden_at_first?), one a cell (BoardToken#save_on_its_cell); moved: [{ "id",
# "column", "row" }], tokens shifted with the drawing when the grid grows on every side, or dragged; shown: [{ "id",
# "hidden" }], tokens hidden from the players or shown (the numbering of BoardToken follows); removed: ids of tokens of
# the map. Then, the drawing and the grid saved, every token of the map outside the grid or on a blocked zone painted
# by the game master is taken away (Anthony's decision of 30 November: a token a player moved meanwhile, outside a grid
# made smaller). Gives the characters whose tokens changed, or nil when one could not be put or moved (the caller rolls
# back)
class BoardTokensEditor
  # Moved tokens go through cells no token can stand on first: they may take each other's cells (one a cell)
  AWAY = 1000

  def initialize(game_table, board_map)
    @game_table = game_table
    @board_map = board_map
    @rolled_tokens = []
    @awaiting_tokens = []
  end

  # The keys of the places of the strip whose tokens just rolled their initiative (« token-12 token-13 »)
  def rolled_keys
    @rolled_tokens.map { |token| CombatStrip.place_key(token.character, token) }.join(" ").presence
  end

  # The players whose characters just joined a preparation with initiative: each gets the window of the roll
  def awaited_participations
    @awaiting_tokens.map { |token| token.character.participation }
  end

  def call(added: [], removed: [], moved: [], shown: [])
    taken_away = take_away(@board_map.board_tokens.where(id: Array(removed)).includes(:character).to_a)
    shifted = move_tokens(Array(moved))
    seen = Array(shown).map { |token| show_token(token) }
    put = Array(added).map { |token| put_token(token) }
    return nil if shifted.nil? || (seen + put).include?(nil)

    (taken_away + shifted + seen + put + take_away_tokens_off_the_map).map(&:character).uniq
  rescue ActiveRecord::RecordNotUnique
    # A cell taken meanwhile (a player moved a token onto it): refused like a token that could not be put
    nil
  end

  private

  # The moved tokens, or nil when a cell sent is not a number
  def move_tokens(moved)
    cells = moved.map { |move| move.values_at("column", "row").map { |value| Integer(value, exception: false) } }
    return nil if cells.flatten.include?(nil)

    tokens = @board_map.board_tokens.where(id: moved.pluck("id")).includes(:character).index_by(&:id)
    tokens.each_value { |token| token.update_columns(column: token.column + AWAY) }
    moved.zip(cells).filter_map do |move, (column, row)|
      tokens[move["id"]]&.tap { |token| token.update_columns(column:, row:) }
    end
  end

  def take_away_tokens_off_the_map
    blocked = Array(@board_map.layout["blocked"])
    off_the_map = @board_map.board_tokens.includes(:character).select do |token|
      !inside_the_grid?(token) || blocked.include?("#{token.column},#{token.row}")
    end
    take_away(off_the_map)
  end

  # Each leaves the turn by turn first (TurnByTurns::Visibility: the turn passes on if it was its)
  def take_away(tokens)
    tokens.each { |token| TurnByTurns::Visibility.new(token).leave }
    tokens.each(&:destroy)
  end

  def inside_the_grid?(token)
    token.column.between?(0, @board_map.columns - 1) && token.row.between?(0, @board_map.rows - 1)
  end

  def show_token(change)
    token = @board_map.board_tokens.find_by(id: change["id"])
    token if token && with_the_turns(token) { |visibility| visibility.change(hidden: change["hidden"] == true) }
  end

  def put_token(token)
    character = @game_table.characters.placeable_on_the_board.find_by(id: token["character_id"])
    return nil unless character

    placed = @board_map.board_tokens.build(character:, column: token["column"], row: token["row"],
                                           hidden: BoardToken.hidden_at_first?(character))
    return nil unless placed.save_on_its_cell

    with_the_turns(placed, &:put)
    placed
  end

  # A token shown or put during a turn by turn joins it as a reinforcement; those which rolled are kept, for the strip
  # of the game master to show their rolls a moment, and the players' characters whose roll is awaited
  def with_the_turns(token)
    visibility = TurnByTurns::Visibility.new(token)
    yield(visibility).tap do
      @rolled_tokens << token if visibility.rolled?
      @awaiting_tokens << token if visibility.awaits_roll?
    end
  end
end
