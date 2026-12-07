# The live streams of a game table (the game room: dice, chat, tokens), heard only by the people at the table: its
# game master and its accepted players, checked again at every subscription. A second stream, for the game master
# only, carries what the players must not see (hidden NPCs, secret rolls). A third one, for one participation only,
# carries what a single person may see (the token of their character, hidden from the others). Put in a page by
# game_table_stream_from(game_table) (GameTableStreamsHelper), sent to with the usual Turbo broadcasts:
# Turbo::StreamsChannel.broadcast_append_to(game_table, ...), for the game master
# (game_table, GameTableChannel::GAME_MASTER_AUDIENCE, ...), for one person (game_table, participation, ...).
#
# Turbo's own channel only checks the signature of a stream name, never who listens, and a signed name never expires:
# a player removed from the table could keep listening with the name of their old page. So the names of this channel
# are signed for it alone (SIGNATURE_PURPOSE), which Turbo's channel refuses. Never write turbo_stream_from game_table
# in a page: it would give a name that Turbo's channel accepts.
#
# The stream of the whole table, heard from the game room (room_presence), also says who is in the room: coming in,
# then every few seconds while the room is open (RoomPresences: the chat says who comes in and who leaves)
class GameTableChannel < Turbo::StreamsChannel
  SIGNATURE_PURPOSE = :game_table_stream
  GAME_MASTER_AUDIENCE = "game_master".freeze
  ROOM_PRESENCE_EVERY = 5.seconds

  periodically :keep_room_presence, every: ROOM_PRESENCE_EVERY

  def self.signed_stream_name_for(game_table, game_master_only: false, participation: nil)
    stream_name = stream_name_for(game_table, game_master_only:, participation:)
    Turbo.signed_stream_verifier.generate(stream_name, purpose: SIGNATURE_PURPOSE)
  end

  def self.stream_name_for(game_table, game_master_only: false, participation: nil)
    stream_name_from(streamables_for(game_table, game_master_only:, participation:))
  end

  def self.streamables_for(game_table, game_master_only:, participation:)
    return [game_table, participation] if participation

    game_master_only ? [game_table, GAME_MASTER_AUDIENCE] : [game_table]
  end

  def subscribed
    stream_name = access.stream_name_heard(params[:signed_stream_name])
    return reject unless stream_name

    stream_from stream_name
    enter_room(stream_name) if params[:room_presence]
  end

  private

  # Only the stream of the whole table counts (the one of the game master or of a player comes with it)
  def enter_room(stream_name)
    game_table_id, audience = stream_name.split(":", 2)
    return if audience

    @room_participation = access.participation_at(GlobalID::Locator.locate(game_table_id, only: GameTable))
    RoomPresences::Arrival.new(@room_participation).call
  end

  # A participation removed meanwhile: its connection is closed a second later (Participation#reconnect_live_streams)
  def keep_room_presence
    return unless @room_participation

    RoomPresences::Arrival.new(@room_participation).call
  rescue ActiveRecord::RecordNotFound
    @room_participation = nil
  end

  def access
    @access ||= TableStreamAccess.new(current_user)
  end
end
