# The live streams of a game table in a page, through GameTableChannel (never turbo_stream_from, see the channel).
# room_presence: the stream of the whole table, heard from the game room, says who is in the room (RoomPresences).
# permanent: an id kept from one page to the next; a refresh of the game room keeps the stream listening, instead of
# leaving it and subscribing again (decision of 1 December: a second without it, and the broadcasts of that second lost)
module GameTableStreamsHelper
  def game_table_stream_from(game_table, game_master_only: false, participation: nil, room_presence: false,
                             permanent: nil)
    signed_stream_name = GameTableChannel.signed_stream_name_for(game_table, game_master_only:, participation:)
    tag.turbo_cable_stream_source(channel: GameTableChannel.name, 'signed-stream-name': signed_stream_name,
                                  id: permanent, data: { room_presence: (true if room_presence),
                                                         turbo_permanent: (true if permanent) })
  end

  # The three streams of the game room, kept through its refreshes: the whole table (which also says who is in the
  # room), then the game master's own or the one of the player
  def game_room_streams(game_room)
    game_table = game_room.game_table
    table = game_table_stream_from(game_table, room_presence: true, permanent: "game-room-stream-#{game_table.id}")
    safe_join([table, own_game_room_stream(game_room)])
  end

  private

  def own_game_room_stream(game_room)
    game_table = game_room.game_table
    if game_room.game_master?
      return game_table_stream_from(game_table, game_master_only: true,
                                                permanent: "game-room-stream-#{game_table.id}-game-master")
    end

    game_table_stream_from(game_table, participation: game_room.participation,
                                       permanent: "game-room-stream-participation-#{game_room.participation.id}")
  end
end
