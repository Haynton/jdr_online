module SheetTemplates
  # What a fighter may do on its turn besides moving (character_fields.turn_actions, decision of 4 December): one line
  # each, a key and a label in the words of the game (« Action », « Action bonus », « Réaction »), spent by a click on
  # the card of the player and given back when its turn starts again (TokenTurnActions), with a shorter word for the
  # line of the turn card if needed (« Bonus »). A template without them shows none
  class TurnActionsCheck < Check
    PARAMETERS = %w[key label short].freeze
    MAX_ACTIONS = 8
    SHORT_MAX_LENGTH = 16

    def call
      turn_actions = @sheet_template.character_fields.to_h["turn_actions"]
      return [] if turn_actions.nil?
      return [[:invalid_turn_actions, { count: MAX_ACTIONS }]] unless valid_list?(turn_actions)

      turn_actions.flat_map { |turn_action| turn_action_errors(turn_action) } + duplicate_errors(turn_actions)
    end

    private

    def valid_list?(turn_actions)
      turn_actions.is_a?(Array) && turn_actions.all?(Hash) && turn_actions.size.between?(1, MAX_ACTIONS)
    end

    def turn_action_errors(turn_action)
      key = turn_action["key"].to_s
      errors = (turn_action.keys - PARAMETERS).map do |parameter|
        [:unknown_turn_action_parameter, { key:, parameter: }]
      end
      errors << [:invalid_turn_action_key, { key: }] unless valid_key?(turn_action["key"])
      unless valid_label?(turn_action["label"])
        errors << [:invalid_turn_action_label, { key:, count: LABEL_MAX_LENGTH }]
      end
      return errors if !turn_action.key?("short") || valid_short?(turn_action["short"])

      errors << [:invalid_turn_action_short, { key:, count: SHORT_MAX_LENGTH }]
    end

    def valid_short?(short)
      valid_label?(short) && short.length <= SHORT_MAX_LENGTH
    end

    def duplicate_errors(turn_actions)
      keys = turn_actions.pluck("key").compact
      keys.select { |key| keys.count(key) > 1 }.uniq.map { |key| [:duplicate_turn_action, { key: }] }
    end
  end
end
