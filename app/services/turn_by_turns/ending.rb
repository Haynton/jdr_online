module TurnByTurns
  # « Annuler », « Fin du tour par tour », or another map on the board: the tokens shown during the preparation are
  # shown to the players first (PendingShows), then the order and the rolls are cleared (TurnByTurn#clear_the_order)
  class Ending
    def initialize(game_table)
      @game_table = game_table
    end

    # Gives the characters whose tokens the players see now
    def call
      turn_by_turn = @game_table.turn_by_turn
      return [] unless turn_by_turn

      turn_by_turn.with_lock do
        PendingShows.new(@game_table).call.tap { turn_by_turn.destroy! }
      end
    end
  end
end
