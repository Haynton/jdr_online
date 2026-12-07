# The live streams of a game table in a page, through GameTableChannel (never turbo_stream_from, see the channel), each
# with the number of the last message of its journal the page shows (LiveStreamJournal, table_stream_source.js).
# room_presence: the stream of the whole table, heard from the game room, says who is in the room (RoomPresences).
# permanent: an id kept from one page to the next; a refresh of the game room keeps the stream listening, instead of
# leaving it and subscribing again (decision of 1 December: a second without it, and the broadcasts of that second lost)
module GameTableStreamsHelper
  # audience: game_master_only: true, or participation: (GameTableChannel.stream_name_for)
  def game_table_stream_from(game_table, room_presence: false, permanent: nil, position: nil, **audience)
    stream_name = GameTableChannel.stream_name_for(game_table, **audience)
    tag.table_stream_source(
      channel: GameTableChannel.name,
      'signed-stream-name': GameTableChannel.signed_stream_name_for(game_table, **audience),
      position: position || LiveStreamMessage.last_position(stream_name), 'catch-up-url': live_stream_messages_path,
      id: permanent, data: { room_presence: (true if room_presence), turbo_permanent: (true if permanent) }
    )
  end

  # The three streams of the game room, kept through its refreshes: the whole table (which also says who is in the
  # room), then the game master's own or the one of the player. Their numbers read before the room was drawn
  def game_room_streams(game_room)
    game_table = game_room.game_table
    table = game_table_stream_from(game_table, room_presence: true, permanent: "game-room-stream-#{game_table.id}",
                                               position: game_room.stream_positions[:table])
    safe_join([table, own_game_room_stream(game_room)])
  end

  private

  def own_game_room_stream(game_room)
    game_table = game_room.game_table
    position = game_room.stream_positions[:own]
    if game_room.game_master?
      return game_table_stream_from(game_table, game_master_only: true, position:,
                                                permanent: "game-room-stream-#{game_table.id}-game-master")
    end

    game_table_stream_from(game_table, participation: game_room.participation, position:,
                                       permanent: "game-room-stream-participation-#{game_room.participation.id}")
  end
end
