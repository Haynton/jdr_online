# The music of a table, sent to everyone in its game room when the game master changes it, and again to a page that
# lost its connection (RoomResync)
class JukeboxSender
  ELEMENT_ID = "game-room-jukebox".freeze

  def self.current_streams(game_room, _shown)
    [{ action: :replace, target: ELEMENT_ID, method: :morph, partial: "game_rooms/jukebox",
       locals: { game_table: game_room.game_table } }]
  end

  def initialize(game_table)
    @game_table = game_table
  end

  def call
    @game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(
        @game_table,
        target: ELEMENT_ID, attributes: { method: :morph },
        partial: "game_rooms/jukebox", locals: { game_table: @game_table }
      )
    end
  end
end
