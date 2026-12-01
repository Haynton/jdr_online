module TurnByTurns
  class NextTurn
    class NotRunning < StandardError; end

    def initialize(game_table)
      @game_table = game_table
    end

    # from: the fighter whose turn it was on the page of the game master; a second click (the turn already moved on)
    # changes nothing
    def call(from: nil)
      turn_by_turn = @game_table.turn_by_turn
      raise NotRunning unless turn_by_turn&.running?

      turn_by_turn.with_lock do
        next if from.present? && turn_by_turn.current_board_token_id != from.to_i

        move_on(turn_by_turn)
      end
    end

    private

    # Only the fighters, those with a place in the order: a hidden token or a player without a token on the map is not
    # in it; after the last one, the first again, in the next round
    def move_on(turn_by_turn)
      fighters = Order.new(@game_table).fighters.to_a
      index = fighters.index(turn_by_turn.current_board_token)
      following = index && fighters[index + 1]
      return turn_by_turn.update!(current_board_token: following) if following

      turn_by_turn.update!(current_board_token: fighters.first, round: turn_by_turn.round + (index ? 1 : 0))
    end
  end
end
