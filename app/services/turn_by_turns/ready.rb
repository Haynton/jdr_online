module TurnByTurns
  class Ready
    class NotPreparing < StandardError; end

    attr_reader :rolled_characters

    def initialize(game_table, random: Random.new)
      @game_table = game_table
      @random = random
      @rolled_characters = []
    end

    # Under the lock of the turn by turn: a second « Prêt » waits, then finds the turns running; the first fighter is
    # read on the order once every roll is in. Read from the database: cancelled meanwhile, it is not preparing
    def call
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      raise NotPreparing unless turn_by_turn

      turn_by_turn.with_lock do
        raise NotPreparing unless turn_by_turn.preparing?

        @rolled_characters = PlayersInitiatives.new(@game_table, random: @random).call if turn_by_turn.with_initiative
        turn_by_turn.update!(status: :running, round: 1, current_board_token: Order.new(@game_table).fighters.first)
        PendingShows.new(@game_table).call
      end
    rescue ActiveRecord::RecordNotFound
      raise NotPreparing
    end
  end
end
