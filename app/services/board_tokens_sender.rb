class BoardTokensSender
  PLAYER_TOKENS_ID = "game-room-board-tokens-player".freeze
  GAME_MASTER_TOKENS_ID = "game-room-board-tokens-game-master".freeze
  OWN_TOKENS_ID = "game-room-board-own-tokens".freeze

  def self.tokens_id(game_master:)
    game_master ? GAME_MASTER_TOKENS_ID : PLAYER_TOKENS_ID
  end

  def self.current_streams(game_room, _shown)
    [*board_tokens(game_room), *own_tokens(game_room)]
  end

  def self.board_tokens(game_room)
    return [] unless game_room.board_map

    [{ action: :replace, target: tokens_id(game_master: game_room.game_master?), partial: "game_rooms/board_tokens",
       locals: { game_map: game_room.board_map, game_master: game_room.game_master? } }]
  end

  def self.own_tokens(game_room)
    return [] if game_room.game_master?

    [{ action: :replace, target: OWN_TOKENS_ID, partial: "game_rooms/board_own_tokens",
       locals: { game_table: game_room.game_table, participation: game_room.participation } }]
  end
  private_class_method :board_tokens, :own_tokens

  def initialize(game_table)
    @game_table = game_table
  end

  # Nothing to the players while the map is hidden from them: their page has no map to put tokens on
  def call(changed_characters = [])
    return unless @game_table.board_map_seen_by(game_master: false)

    replace_in_the_table_language(
      @game_table,
      target: PLAYER_TOKENS_ID,
      partial: "game_rooms/board_tokens",
      locals: { game_map: @game_table.board_game_map, game_master: false }
    )
    send_own_tokens_to(changed_characters.select(&:pc?).filter_map(&:participation))
  end

  def send_game_master_tokens
    replace_in_the_table_language(
      @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
      target: GAME_MASTER_TOKENS_ID,
      partial: "game_rooms/board_tokens",
      locals: { game_map: @game_table.board_game_map, game_master: true }
    )
  end

  def send_own_tokens_to_every_player
    send_own_tokens_to(@game_table.participations.accepted.player)
  end

  private

  def replace_in_the_table_language(*streamables, **)
    @game_table.in_its_language { Turbo::StreamsChannel.broadcast_replace_to(*streamables, **) }
  end

  def send_own_tokens_to(participations)
    participations.each do |participation|
      replace_in_the_table_language(
        @game_table, participation,
        target: OWN_TOKENS_ID,
        partial: "game_rooms/board_own_tokens",
        locals: { game_table: @game_table, participation: }
      )
    end
  end
end
