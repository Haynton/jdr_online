# Through GameTableChannel, never turbo_stream_from. permanent: a refresh of the room keeps the stream listening
# (decision of 1 December: subscribing again lost the messages of that second)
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
