module SheetTemplates
  # The events of the template that a game master puts on a map of a table (character_fields.map_events, decision of
  # 29 November: the traps of the game, declared by the template, never written in the code): a list where each event
  # has a key (unique), a label and its rule (description, told to the game master when a token walks on it); fall: true
  # for a fall, which the players may answer (ReactionTriggers::Fall: Feather Fall)
  class MapEventsCheck < Check
    PARAMETERS = %w[key label description fall].freeze
    DESCRIPTION_MAX_LENGTH = 800

    def call
      events = @sheet_template.character_fields.to_h["map_events"]
      return [] if events.nil?
      return [[:invalid_map_events, {}]] unless events.is_a?(Array) && events.all?(Hash)

      events.flat_map { |event| event_errors(event) } + duplicate_errors(events)
    end

    private

    def event_errors(event)
      unknown_parameter_errors(event) + key_errors(event) + label_errors(event) + description_errors(event) +
        fall_errors(event)
    end

    def fall_errors(event)
      return [] if [nil, true, false].include?(event["fall"])

      [[:invalid_map_event_fall, { event: event_name(event) }]]
    end

    def unknown_parameter_errors(event)
      (event.keys - PARAMETERS).map do |parameter|
        [:unknown_map_event_parameter, { event: event_name(event), parameter: parameter }]
      end
    end

    def key_errors(event)
      return [] if valid_key?(event["key"])

      [[:invalid_map_event_key, { key: event["key"].to_s }]]
    end

    def label_errors(event)
      return [] if valid_label?(event["label"])

      [[:invalid_map_event_label, { key: event["key"].to_s, count: LABEL_MAX_LENGTH }]]
    end

    def description_errors(event)
      description = event["description"]
      return [] if description.nil?
      return [] if description.is_a?(String) && description.length <= DESCRIPTION_MAX_LENGTH

      [[:invalid_map_event_description, { event: event_name(event), count: DESCRIPTION_MAX_LENGTH }]]
    end

    def duplicate_errors(events)
      keys = events.pluck("key").compact
      keys.select { |key| keys.count(key) > 1 }.uniq.map { |key| [:duplicate_map_event, { key: key }] }
    end

    # Its label as the game master wrote it, else its key
    def event_name(event)
      event["label"].presence || event["key"].to_s
    end
  end
end
