module GeneralActionEffects
  # Its speed once more for the moves of this turn (TokenMovement#allowance_cells), until its next turn
  class Dash
    KEY = "dash".freeze

    def self.apply(token)
      token.update!(movement_dashes: token.movement_dashes + 1)
    end

    def self.undo(token)
      token.update!(movement_dashes: [token.movement_dashes - 1, 0].max)
    end
  end
end
