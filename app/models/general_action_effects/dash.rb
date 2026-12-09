module GeneralActionEffects
  # Its speed once more for the moves of this turn (TokenMovement#allowance_cells), until its next turn
  class Dash
    KEY = "dash".freeze
    PARAMETER = nil

    def self.value_errors(_value, _settings) = []

    def self.apply(token, _action, _resource, **)
      token.update!(movement_dashes: token.movement_dashes + 1)
      {}
    end

    def self.undo(token, _params)
      token.update!(movement_dashes: [token.movement_dashes - 1, 0].max)
    end
  end
end
