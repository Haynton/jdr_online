# The drawing of the map of the board changed during the game (ChangedInPlay: the map editor of the room, a trap shown):
# each page of the table gets it again, its own version (BoardHelper#board_layout_data: the players without the
# blocked zones nor the traps hidden from them), in a small element of the board (game_rooms/_board_layout) that the
# page reads to draw the map again without moving the view of anyone (room_map_tools_controller.js)
class BoardLayoutSender
  PLAYER_LAYOUT_ID = "game-room-board-layout-player".freeze
  GAME_MASTER_LAYOUT_ID = "game-room-board-layout-game-master".freeze

  def self.layout_id(game_master:)
    game_master ? GAME_MASTER_LAYOUT_ID : PLAYER_LAYOUT_ID
  end

  def self.current_streams(game_room, _shown)
    board_map = game_room.board_map
    return [] unless board_map&.drawn?

    [{ action: :replace, target: layout_id(game_master: game_room.game_master?), partial: "game_rooms/board_layout",
       locals: { game_map: board_map, game_master: game_room.game_master? } }]
  end

  def initialize(game_table)
    @game_table = game_table
  end

  def call
    send_layout(game_master: false)
    send_layout(game_master: true)
  end

  private

  def send_layout(game_master:)
    board_map = @game_table.board_map_seen_by(game_master:)
    return unless board_map&.drawn?

    audience = game_master ? [@game_table, GameTableChannel::GAME_MASTER_AUDIENCE] : [@game_table]
    @game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(*audience, target: self.class.layout_id(game_master:),
                                                            partial: "game_rooms/board_layout",
                                                            locals: { game_map: board_map, game_master: })
    end
  end
end
