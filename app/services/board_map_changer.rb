class BoardMapChanger
  PLAYER_BOARD_ID = "game-room-board-player".freeze
  GAME_MASTER_BOARD_ID = "game-room-board-game-master".freeze

  def self.board_id(game_master:)
    game_master ? GAME_MASTER_BOARD_ID : PLAYER_BOARD_ID
  end

  def self.send_board(game_table, game_master: false)
    audience = game_master ? [game_table, GameTableChannel::GAME_MASTER_AUDIENCE] : [game_table]
    game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(
        *audience,
        target: board_id(game_master:),
        partial: "game_rooms/board",
        locals: { game_table:, game_master: }
      )
    end
  end

  # The whole board only when the page shows another map: it closes the map editor and starts the view again
  def self.current_streams(game_room, shown)
    return [] if shown[:board_map].to_s == game_room.board_map&.board_key.to_s

    [{ action: :replace, target: board_id(game_master: game_room.game_master?), partial: "game_rooms/board",
       locals: { game_table: game_room.game_table, game_master: game_room.game_master? } }]
  end

  # shown: false puts the map on the board hidden from the players (a new map drawn in the map editor of the room, until
  # « Terminer »)
  def initialize(game_table, game_map, shown: true)
    @game_table = game_table
    @game_map = game_map
    @shown = shown
  end

  def call
    ends_the_fight = ends_the_fight?
    GameTable.transaction do
      TurnByTurns::Ending.new(@game_table).call if ends_the_fight
      @game_table.update!(board_game_map: @game_map, board_map_shown: @shown)
      BoardTokenCopier.new(@game_map).call if @game_map
    end
    self.class.send_board(@game_table)
    BoardTokensSender.new(@game_table).send_own_tokens_to_every_player
    tell_the_end_of_the_fight if ends_the_fight
  end

  private

  # Another map on the board ends the turn by turn (decision of 1 December: a fight is played on its map); the same
  # map sent again (« Terminer » in the map editor of the room) keeps it
  def ends_the_fight?
    @game_table.turn_by_turn.present? && @game_table.board_game_map_id != @game_map&.id
  end

  def tell_the_end_of_the_fight
    TurnByTurns::StripSender.new(@game_table).to_everyone
    TurnByTurns::InitiativePromptsSender.new(@game_table).call
  end
end
