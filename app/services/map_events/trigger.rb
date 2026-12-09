module MapEvents
  # A player's token has walked on cells of the board (TokenMovement#walk_for_a_player): each event of the map on one of
  # them but the cell it left (a trap of the game of the table, put in the map editor) tells the game master, and him
  # alone (decision of 29 November: he asks for the roll and applies what follows), in a line of the chat with the rule
  # of the event: « Aria marche sur « Fosse cachée » ». Every time a token walks on it. An event the template no longer
  # declares says nothing. An event set as a fall (fall: true) offers their reaction to the players who may slow it
  # (ReactionOffers::InRange: Feather Fall)
  class Trigger
    def initialize(token, walk)
      @token = token
      @walk = walk
    end

    def call
      declared = events_walked_on.filter_map { |event| declared_events[event["key"]] }
      declared.each { |event| tell_game_master(event) }
      ReactionOffers::InRange.new(@token, ReactionTriggers::Fall::KEY).call if declared.any? { |event| event["fall"] }
    end

    private

    def events_walked_on
      cells = @walk.drop(1)
      Array(@token.game_map.layout["events"]).select { |event| cells.include?(event.values_at("column", "row")) }
    end

    def declared_events
      @declared_events ||= game_table.map_events.index_by { |event| event["key"] }
    end

    def tell_game_master(event)
      ChatMessage.record_event(game_table, :map_event_triggered,
                               game_master_only: true, character: @token.character.name,
                               event: event["label"], rule: event["description"].to_s)
    end

    def game_table
      @token.game_map.game_table
    end
  end
end
