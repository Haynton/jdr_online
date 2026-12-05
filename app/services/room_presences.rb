# Who is in the game room of a table (decision of 1 December): the chat says who comes in (the game master as « Le MJ »,
# a player by the name of their character), and a green dot on their place in the call and their portrait in the
# strip of the fighters says who is there. Leaving only turns the dot off: a departure is known late (15 seconds
# without news), and written in the chat it came after the next arrival (Julien's review, decision of Anthony)
module RoomPresences
  # The event of an arrival, for a player and for the game master
  ARRIVAL_EVENT_KEYS = { player: :entered_room, game_master: :game_master_entered_room }.freeze
  # The places of a person that carry the dot (game_rooms/_presence_dot), or show only while they are in the room: the
  # line of their character in the panel « Personnages » and in the map editor of the room
  # (game_rooms/panels/_player_tokens)
  PLACES = %i[video combat tokens map_editor].freeze

  def self.record_arrival(participation)
    game_table = participation.game_table
    return ChatMessage.record_event(game_table, ARRIVAL_EVENT_KEYS[:game_master]) if participation.game_master?

    ChatMessage.record_event(game_table, ARRIVAL_EVENT_KEYS[:player], person: participation.played_name)
  end

  # The markers of the dots of this person, sent again to the whole table
  def self.show(participation)
    PLACES.each do |place|
      Turbo::StreamsChannel.broadcast_replace_to(
        participation.game_table,
        target: marker_id(participation, place), partial: "game_rooms/presence_marker",
        locals: { participation: participation, place: place }
      )
    end
  end

  def self.marker_id(participation, place)
    "#{place}-presence-#{participation.id}"
  end
end
