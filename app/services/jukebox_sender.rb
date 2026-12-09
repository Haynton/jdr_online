# The music of a table, sent to everyone in its game room when the game master changes it, and again to a page that
# lost its connection (RoomResync); what plays in « Jukebox », to the game master only
class JukeboxSender
  ELEMENT_ID = "game-room-jukebox".freeze
  NOW_PLAYING_ID = "game-room-jukebox-now-playing".freeze
  NOW_PLAYING_PARTIAL = "game_rooms/panels/jukebox_now_playing".freeze

  def self.current_streams(game_room, _shown)
    locals = { game_table: game_room.game_table }
    streams = [{ action: :replace, target: ELEMENT_ID, method: :morph, partial: "game_rooms/jukebox", locals: }]
    return streams unless game_room.game_master?

    streams << { action: :replace, target: NOW_PLAYING_ID, method: :morph, partial: NOW_PLAYING_PARTIAL, locals: }
  end

  def initialize(game_table)
    @game_table = game_table
  end

  def call
    @game_table.in_its_language do
      send_to([@game_table], ELEMENT_ID, "game_rooms/jukebox")
      send_to([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE], NOW_PLAYING_ID, NOW_PLAYING_PARTIAL)
    end
  end

  private

  def send_to(audience, target, partial)
    Turbo::StreamsChannel.broadcast_replace_to(*audience, target:, attributes: { method: :morph }, partial:,
                                                          locals: { game_table: @game_table })
  end
end
