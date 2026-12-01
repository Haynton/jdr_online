module TurnByTurns
  class Ready
    class NotPreparing < StandardError; end

    def initialize(game_table, random: Random.new)
      @game_table = game_table
      @random = random
    end

    # Under the lock of the turn by turn: a second « Prêt » waits, then finds the turns running; the first fighter is
    # read on the order once every roll is in
    def call
      turn_by_turn = @game_table.turn_by_turn
      raise NotPreparing unless turn_by_turn

      turn_by_turn.with_lock do
        raise NotPreparing unless turn_by_turn.preparing?

        PlayersInitiatives.new(@game_table, random: @random).call if turn_by_turn.with_initiative
        turn_by_turn.update!(status: :running, round: 1, current_board_token: Order.new(@game_table).fighters.first)
        show_the_tokens_shown_during_the_preparation
      end
    end

    private

    # The characters whose tokens the players see now, for the board to send them
    def show_the_tokens_shown_during_the_preparation
      Order.new(@game_table).fighters.where(hidden: true).includes(:character).map do |token|
        token.update!(hidden: false)
        token.character
      end
    end
  end
end
