# Who is in the game room of a table, written in its chat when they come in or leave (decision of 1 December): the
# game master as « Le MJ », a player by the name of their character
module RoomPresences
  # The event of each movement, for a player and for the game master (written in full, never built from a name)
  EVENT_KEYS = {
    entered_room: { player: :entered_room, game_master: :game_master_entered_room },
    left_room: { player: :left_room, game_master: :game_master_left_room }
  }.freeze

  def self.record(participation, movement)
    keys = EVENT_KEYS.fetch(movement)
    return ChatMessage.record_event(participation.game_table, keys[:game_master]) if participation.game_master?

    ChatMessage.record_event(participation.game_table, keys[:player], person: participation.played_name)
  end
end
