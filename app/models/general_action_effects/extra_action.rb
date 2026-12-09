module GeneralActionEffects
  # One more action of the turn on this turn (Action Surge: « gains »: "action"), counted by
  # TokenTurnActions#turn_actions_available and drawn as one more diamond before its name
  class ExtraAction
    KEY = "extra_action".freeze
    PARAMETER = "gains".freeze

    def self.value_errors(value, settings)
      keys = Array(settings["turn_actions"]).grep(Hash).pluck("key")
      keys.include?(value) ? [] : [:invalid_general_action_gains]
    end

    def self.apply(token, action, _resource, **)
      token.gain_turn_action(action[PARAMETER])
      { "gains" => action[PARAMETER] }
    end

    def self.undo(token, params)
      token.lose_turn_action(params["gains"]) if params["gains"]
    end
  end
end
