# The panel of the turn (decisions of 3 December): what the fighter whose turn it is has for its turn, block by
# block. A player sees it above the strip, on the turn of their character or of one of its companions
# (game_rooms/_turn_panel); the game master in the quick sheet of the fighter whose turn it is
module TurnPanelHelper
  # In their order, each shown when the token answers its question. Later: the actions of the fighter (attack, spell,
  # item, skills) and what else serves on a turn, a line each
  BLOCKS = [{ partial: "game_rooms/turn_panel/movement", shown_if: :allowance_cells }].freeze

  # The token whose turn it is, when the turns run and this player plays it: their character or one of its companions
  def player_turn_token(game_room)
    return if game_room.game_master?

    turn_by_turn = game_room.game_table.turn_by_turn
    token = turn_by_turn.current_board_token if turn_by_turn&.running?
    token if token&.movable_by?(game_room.participation)
  end

  def turn_panel_blocks(token)
    BLOCKS.select { |block| token.public_send(block[:shown_if]) }.pluck(:partial)
  end

  def turn_panel_title(token)
    return t("game_rooms.turn_panel.your_turn") unless token.character.companion?

    t("game_rooms.turn_panel.companion_turn", name: token.character.name)
  end

  # Sent again after a drop on its turn (GameTables::BoardTokens::MovesController)
  def turn_movement_sent?(token)
    token.its_turn? && token.allowance_cells.present?
  end

  # A number of cells in the distance of the template (« 4,5 m »)
  def turn_panel_distance(token, cells)
    grid = token.character.game_table.grid
    distance = number_with_precision(cells * grid["cell_length"].to_d, precision: 1, strip_insignificant_zeros: true)
    t("game_rooms.board.move_distance", distance:, unit: grid["unit"])
  end

  def turn_movement_percent(token)
    allowance = token.allowance_cells
    allowance.positive? ? 100 * token.remaining_cells / allowance : 0
  end
end
