module MapLayouts
  # Checks the events put on a map of a table (the list "events" of its layout, decision of 29 November): each one
  # { "key", "column", "row", "hidden" } (hidden true or false: the game master chooses whether the players see it), an
  # event declared by the template of the table (GameTable#map_events: its traps), on a cell of the grid, never two on
  # the same cell. A token may stand on it: a token of a player that walks onto it tells the game master
  # (MapEvents::Trigger). A map of « Mes cartes » has none: it belongs to no table, so to no game. Gives the first
  # error, [type, options], or nil
  class EventsCheck
    EVENT_KEYS = %w[key column row hidden].freeze

    def initialize(map, events)
      @map = map
      @events = events
    end

    def call
      return if @events.empty?
      return [:events_without_table, {}] unless @map.respond_to?(:game_table) && @map.game_table
      return [:invalid_event, {}] unless @events.all? { |event| well_formed?(event) }

      unknown_key = @events.pluck("key").find { |key| declared_keys.exclude?(key) }
      return [:unknown_event, { event: unknown_key }] if unknown_key

      placement_error
    end

    private

    def placement_error
      cells = @events.map { |event| event.values_at("column", "row") }
      return [:event_outside_grid, {}] unless cells.all? { |column, row| column < @map.columns && row < @map.rows }

      [:events_overlap, {}] unless cells.uniq.size == cells.size
    end

    def well_formed?(event)
      return false unless event.is_a?(Hash) && event.keys.sort == EVENT_KEYS.sort && event["key"].is_a?(String)

      event.values_at("column", "row").all? { |value| value.is_a?(Integer) && value >= 0 } &&
        [true, false].include?(event["hidden"])
    end

    def declared_keys
      @declared_keys ||= @map.game_table.map_events.pluck("key")
    end
  end
end
