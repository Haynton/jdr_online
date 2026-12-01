module TurnByTurns
  # « Annuler », « Fin du tour par tour », or another map on the board: the tokens shown during the preparation are
  # shown to the players first (PendingShows), then the order and the rolls are cleared (TurnByTurn#clear_the_order)
  class Ending
    def initialize(game_table)
      @game_table = game_table
    end

    # Gives the characters whose tokens the players see now. Read from the database, and gone meanwhile (ended by
    # another request at the same moment): nothing left to do
    def call
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      return [] unless turn_by_turn

      turn_by_turn.with_lock do
        PendingShows.new(@game_table).call.tap { turn_by_turn.destroy! }
      end
    rescue ActiveRecord::RecordNotFound
      []
    ensure
      forget_the_turn_by_turn
    end

    private

    # The table keeps the destroyed turn by turn in memory, and so do its participations (the same table): every
    # strip sent next would still show the fight
    def forget_the_turn_by_turn
      @game_table.association(:turn_by_turn).reset
    end
  end
end
