module BoardHelper
  # The creature in hand (game_tables/show): a bubble at the top on a phone; from 768 px, a small label under the
  # pointer (room_board_controller.js#placeHintAtPointer), seen only while the pointer is over the map
  PLACING_HINT_CLASSES = %w[
    absolute top-22 left-1/2 z-40 flex max-w-[calc(100%-2rem)] -translate-x-1/2 items-center gap-2.5 py-2 pr-4 pl-2
    text-sm text-ink md:pointer-events-none md:max-w-none md:translate-x-0 md:rounded-lg md:px-2.5 md:py-1 md:text-xs
    md:font-medium md:not-data-at-pointer:invisible
  ].join(" ").freeze
  ZOOM_ACTIONS = %w[
    wheel->board-zoom#zoomOrMoveWithWheel:!passive gesturestart->board-zoom#startGesture:!passive
    gesturechange->board-zoom#zoomWithGesture:!passive pointerdown->board-zoom#pressPointer
    pointermove->board-zoom#movePointer pointerup->board-zoom#releasePointer
    pointercancel->board-zoom#releasePointer pointerenter->board-zoom#enterMap pointerleave->board-zoom#leaveMap
  ].join(" ").freeze
  MOVING_KEYS_ACTIONS = %w[
    keydown.space@window->board-zoom#holdSpace keyup.space@window->board-zoom#releaseSpace
    keydown.h@window->board-zoom#toggleHandWithKey board:covered@window->board-zoom#keepClearOf
  ].join(" ").freeze
  GAME_MASTER_ACTIONS = %w[
    pointerdown->room-board#notePointerDown click->room-board#clickBoard
    contextmenu->room-board#dropCreatureWithRightClick contextmenu->room-board#openTokenMenuWithRightClick
    pointermove->room-board#followHand pointerleave->room-board#hideHand
    pointerdown->room-map-tools#notePress pointerdown->room-map-tools#pressTrap pointermove->room-map-tools#dragTrap
    pointerup->room-map-tools#dropTrap pointercancel->room-map-tools#cancelTrapDrag
    pointerdown->room-map-editor#startStroke
    pointermove->room-map-editor#continueStroke
    pointerup->room-map-editor#endStroke pointercancel->room-map-editor#endStroke
    pointerleave->room-map-editor#clearMarks pointerleave->room-map-editor#forgetCellUnderPointer
    contextmenu->room-map-editor#dropWithRightClick
    click->room-map-tools#clickBoard
  ].join(" ").freeze
  # A plain click of a player on the map closes the open panels (decision of 29 November)
  PLAYER_ACTIONS = "pointerdown->room-board#notePointerDown click->room-board#clickBoardAsPlayer".freeze
  TOKEN_MENU_ITEM_CLASSES = %w[
    rounded-lg px-2.5 py-2 text-left text-sm font-medium transition-colors hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # An action of the menu of a token: an icon in a square of 40 px, the aside held in the gold tone while it lasts
  TOKEN_MENU_ICON_CLASSES = %w[
    grid size-10 cursor-pointer place-items-center rounded-lg text-ink transition-colors hover:bg-surface-raised
    aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink focus-visible:outline-2
    focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def board_map_data(board_map, game_master:)
    game_master ? game_master_board_data(board_map) : player_board_data(board_map)
  end

  def board_zoom_data(board_map)
    { controller: "board-zoom", action: MOVING_KEYS_ACTIONS,
      board_zoom_columns_value: board_map.columns, board_zoom_rows_value: board_map.rows }
  end

  def empty_board_text(game_master:)
    game_master ? t("game_rooms.board.empty_for_game_master") : t("game_rooms.board.empty_for_players")
  end

  def board_map?(game_room, game_map)
    game_room.game_table.board_game_map_id == game_map.id
  end

  def board_map_button_classes
    "#{button_classes(:secondary, size: :compact)} h-7 px-2.5 text-xs select-none " \
      "aria-pressed:border-chosen-line aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink"
  end

  private

  def game_master_board_data(board_map)
    actions = "#{ZOOM_ACTIONS} #{BoardMovesHelper::MOVE_ACTIONS} #{GAME_MASTER_ACTIONS}"
    layout = board_map.layout.except(*BoardLayoutHelper::KEPT_FROM_GAME_MASTER)
    shared_board_data(board_map, layout).merge(action: actions, map_preview_show_natural_blocks_value: true,
                                               hidden_from_players: !board_map.game_table.board_map_shown?)
  end

  def player_board_data(board_map)
    shared_board_data(board_map, layout_for_players(board_map))
      .merge(action: "#{ZOOM_ACTIONS} #{BoardMovesHelper::MOVE_ACTIONS} #{PLAYER_ACTIONS}")
  end

  def shared_board_data(board_map, layout)
    game_map_preview_data(board_map).merge(room_board_target: "map", board_zoom_target: "map",
                                           room_map_tools_target: "map", room_map_editor_target: "map",
                                           game_map_id: board_map.id, **board_passage_data(board_map),
                                           map_preview_layout_value: layout.to_json,
                                           map_preview_ground_dots_value: false,
                                           map_preview_token_characters_value: {}.to_json)
  end
end
