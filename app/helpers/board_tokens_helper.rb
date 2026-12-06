# The tokens on the board of the game room (game_rooms/_board_tokens, _board_own_tokens, BoardTokensSender): what the
# page reads of each token, for the game master or for the players. Apart from BoardHelper (the board itself), which
# grew too long with them
module BoardTokensHelper
  def board_tokens_data(game_map, game_master:)
    version, tokens = game_map.numbered_tokens(board_tokens_seen(game_map, game_master:))
    data = { room_board_target: "tokens", tokens_map_id: game_map.id, tokens_version: version,
             tokens: board_tokens_json(tokens, game_master:) }
    return data unless game_master

    # The map editor of the room follows the pawns moved by the players while it is open (room_map_editor_controller.js)
    data.merge(blocked_cells: board_blocked_cells_json(game_map), room_map_editor_target: "boardTokens")
  end

  def board_tokens_json(tokens, game_master:)
    tokens.map { |token| board_token_data(token, game_master:) }.to_json
  end

  # The tokens of a player's own character hidden from the others: only on their own stream (BoardTokensSender)
  def board_own_tokens_data(game_table, participation)
    board_map = game_table.board_map_seen_by(game_master: false)
    character = participation.character
    version, tokens = board_map && character ? numbered_own_hidden_tokens(board_map, character) : [nil, []]
    { room_board_target: "tokens", game_map_id: board_map&.id, tokens_map_id: board_map&.id, tokens_version: version,
      tokens: tokens.map { |token| board_token_data(token, game_master: false) }.to_json,
      movable_character_ids: board_movable_character_ids(character).to_json }
  end

  def board_blocked_cells_json(game_map)
    (game_map.drawn? ? game_map.passage.blocked_cells : []).to_json
  end

  def board_token_picture(character)
    rails_blob_path(character.avatar, only_path: true) if character.avatar.attached?
  end

  # The token of a player's character names its player in the video call: a click on it
  # talks to them in an aside (Anthony's request of 1 December, video_call_controller.js). Nothing for a creature
  def board_token_video_identity(character)
    VideoCalls::AccessToken.identity_of(character.participation) if character.pc? && character.participation
  end

  private

  def board_tokens_seen(game_map, game_master:)
    tokens = game_map.board_tokens.includes(character: [:game_table, :participation, { avatar_attachment: :blob }])
    game_master ? tokens : tokens.where(hidden: false)
  end

  def numbered_own_hidden_tokens(board_map, character)
    board_map.numbered_tokens(board_map.board_tokens.where(character:, hidden: true)
                                       .includes(character: [:game_table, :participation,
                                                             { avatar_attachment: :blob }]))
  end

  def board_token_data(token, game_master:)
    character = token.character
    { id: token.id, name: token.displayed_name, kind: character.kind, column: token.column, row: token.row,
      number: token.shown_number, letter: (token.letter if game_master),
      hidden: board_token_hidden?(token, game_master:), down: character.down?,
      picture: board_token_picture(character), character_id: board_token_character_id(character, game_master:),
      character_name: (character.name if game_master),
      video_identity: board_token_video_identity(character), walk: token.last_walk&.dig("cells"),
      walk_cost: (token.last_walk&.dig("cost") if game_master), speed: board_token_speed(token, game_master:) }
  end

  # One turn of its speed, shown for information while it is dragged (room_board_controller.js#showReach): a player's
  # character or a companion for the players, every token for the game master (his creatures too)
  def board_token_speed(token, game_master:)
    token.speed_cells if game_master || token.character.pc? || token.character.companion?
  end

  # A token the game master showed during the preparation stays hidden from the players until « Prêt »: his board
  # shows it as shown, so that its menu offers to hide it again (TurnByTurns::Visibility#hide takes it out of the order)
  def board_token_hidden?(token, game_master:)
    token.hidden? && !(game_master && token.turn_position.present?)
  end

  # A player needs the id only to drag the tokens they move: on a creature, it would tell two renamed tokens apart.
  def board_token_character_id(character, game_master:)
    character.id if game_master || character.pc? || character.companion?
  end
end
