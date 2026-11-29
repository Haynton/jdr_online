# The drawing of the map of the board, for the audience of a page (decisions of 29 November): the game master gets it
# whole but its tokens of the layout (where the game begins: the board has its own, board_tokens); a player without
# the blocked zones (they would tell where nothing can go) nor the traps the game master hides. Read by the board at
# first (BoardHelper) and sent again when the game master changes it during the game (BoardLayoutSender)
module BoardLayoutHelper
  KEPT_FROM_PLAYERS = %w[tokens blocked].freeze
  KEPT_FROM_GAME_MASTER = %w[tokens].freeze

  # A player gets the events the game master shows only (decision of 29 November: the game master chooses): those he
  # hides are not even sent to the page of a player
  def layout_for_players(board_map)
    layout = board_map.layout.except(*KEPT_FROM_PLAYERS)
    shown_events = Array(layout["events"]).select { |event| event["hidden"] == false }
    shown_events.empty? ? layout.except("events") : layout.merge("events" => shown_events)
  end

  # The drawing of the board for the audience of a page, sent again when the game master changes it during the game
  # (game_rooms/_board_layout, BoardLayoutSender): the same as the board shows at first
  def board_layout_data(board_map, game_master:)
    layout = game_master ? board_map.layout.except(*KEPT_FROM_GAME_MASTER) : layout_for_players(board_map)
    { game_map_id: board_map.id, layout: layout.to_json, **board_passage_data(board_map) }
  end

  # What stops a token, for the moves of the page (map_editor/board_moves.js)
  def board_passage_data(board_map)
    passage = board_map.passage
    { blocked_cells: passage&.blocked_cells.to_a.to_json, blocked_sides: passage&.blocked_sides.to_a.to_json }
  end
end
