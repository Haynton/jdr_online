module BoardHelper
  ZOOM_ACTIONS = %w[
    wheel->board-zoom#zoomOrMoveWithWheel:!passive gesturestart->board-zoom#startGesture:!passive
    gesturechange->board-zoom#zoomWithGesture:!passive pointerdown->board-zoom#pressPointer
    pointermove->board-zoom#movePointer pointerup->board-zoom#releasePointer
    pointercancel->board-zoom#releasePointer pointerenter->board-zoom#enterMap pointerleave->board-zoom#leaveMap
  ].join(" ").freeze
  MOVING_KEYS_ACTIONS = %w[
    keydown.space@window->board-zoom#holdSpace keyup.space@window->board-zoom#releaseSpace
    keydown.h@window->board-zoom#toggleHandWithKey
  ].join(" ").freeze
  GAME_MASTER_ACTIONS = %w[
    pointerdown->room-board#notePointerDown click->room-board#clickBoard
    contextmenu->room-board#dropCreatureWithRightClick
    pointermove->room-board#followHand pointerleave->room-board#hideHand
    pointerdown->room-map-tools#notePress pointerdown->room-map-tools#pressTrap pointermove->room-map-tools#dragTrap
    pointerup->room-map-tools#dropTrap pointercancel->room-map-tools#cancelTrapDrag
    pointerdown->room-map-editor#startStroke
    pointermove->room-map-editor#continueStroke
    pointerup->room-map-editor#endStroke pointercancel->room-map-editor#endStroke
    pointerleave->room-map-editor#clearMarks contextmenu->room-map-editor#dropWithRightClick
    click->room-map-tools#clickBoard
  ].join(" ").freeze
  # A plain click of a player on the map closes the open panels (decision of 29 November)
  PLAYER_ACTIONS = "pointerdown->room-board#notePointerDown click->room-board#clickBoardAsPlayer".freeze
  HAND_PRESSED_CLASSES = %w[
    aria-pressed:border-brass aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink
  ].join(" ").freeze
  TOKEN_MENU_ITEM_CLASSES = %w[
    rounded-lg px-2.5 py-2 text-left text-sm font-medium transition-colors hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def board_map_data(board_map, game_master:)
    game_master ? game_master_board_data(board_map) : player_board_data(board_map)
  end

  def board_zoom_data(board_map)
    { controller: "board-zoom", action: MOVING_KEYS_ACTIONS,
      board_zoom_columns_value: board_map.columns, board_zoom_rows_value: board_map.rows }
  end

  def board_tokens_data(game_map, game_master:)
    data = { room_board_target: "tokens", tokens: board_tokens_json(game_map, game_master:) }
    return data unless game_master

    # The map editor of the room follows the pawns moved by the players while it is open (room_map_editor_controller.js)
    data.merge(blocked_cells: board_blocked_cells_json(game_map), room_map_editor_target: "boardTokens")
  end

  def board_tokens_json(game_map, game_master:)
    tokens = game_map.board_tokens.includes(character: { avatar_attachment: :blob })
    seen_tokens = game_master ? tokens : tokens.reject(&:hidden?)
    seen_tokens.map { |token| board_token_data(token, game_master:) }.to_json
  end

  # The tokens of a player's own character hidden from the others: only on their own stream (BoardTokensSender)
  def board_own_tokens_data(game_table, participation)
    board_map = game_table.board_map_seen_by(game_master: false)
    character = participation.character
    tokens = board_map && character ? board_map.board_tokens.where(character:, hidden: true) : BoardToken.none
    { room_board_target: "tokens", game_map_id: board_map&.id,
      tokens: tokens.map { |token| board_token_data(token, game_master: false) }.to_json,
      movable_character_ids: board_movable_character_ids(character).to_json }
  end

  def board_blocked_cells_json(game_map)
    (game_map.drawn? ? game_map.passage.blocked_cells : []).to_json
  end

  def empty_board_text(game_master:)
    game_master ? t("game_rooms.board.empty_for_game_master") : t("game_rooms.board.empty_for_players")
  end

  def board_map?(game_room, game_map)
    game_room.game_table.board_game_map_id == game_map.id
  end

  def board_map_button_classes
    "#{button_classes(:secondary, size: :compact)} h-7 px-2.5 text-xs select-none " \
      "aria-pressed:border-brass aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink"
  end

  def board_token_picture(character)
    rails_blob_path(character.avatar, only_path: true) if character.avatar.attached?
  end

  private

  def board_token_data(token, game_master:)
    character = token.character
    { id: token.id, name: token.displayed_name, kind: character.kind, column: token.column, row: token.row,
      number: token.shown_number, letter: (token.letter if game_master), hidden: token.hidden?,
      picture: board_token_picture(character), character_id: board_token_character_id(character, game_master:),
      custom_name: (token.name if game_master), character_name: (character.name if game_master) }
  end

  # A player needs the id only to drag the tokens they move: on a creature, it would tell two renamed tokens apart.
  def board_token_character_id(character, game_master:)
    character.id if game_master || character.pc? || character.companion?
  end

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
