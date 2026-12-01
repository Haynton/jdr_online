module TurnByTurns
  class NextTurn
    class NotRunning < StandardError; end
    class WaitingForRolls < StandardError; end

    def initialize(game_table)
      @game_table = game_table
    end

    # from: the fighter whose turn it was on the page of the game master; a second click (the turn already moved on)
    # changes nothing. The pause is read under the lock: a reinforcement joining at the same moment (Order, under the
    # same lock) either pauses this turn or the next one, never neither. Read from the database: ended meanwhile, it
    # is not running
    def call(from: nil)
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      raise NotRunning unless turn_by_turn&.running?

      turn_by_turn.with_lock do
        raise WaitingForRolls if AwaitedInitiative.new(@game_table).any?
        next if from.present? && turn_by_turn.current_board_token_id != from.to_i

        move_on(turn_by_turn)
      end
    rescue ActiveRecord::RecordNotFound
      raise NotRunning
    end

    # A fighter leaving the fight on its turn: the turn goes to the one after it; nobody left, it is nobody's turn.
    # The turn by turn ended meanwhile by another request: nothing to pass on
    def pass_over(token)
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      turn_by_turn&.with_lock do
        move_on(turn_by_turn, leaving: token) if turn_by_turn.current_board_token_id == token.id
      end
    rescue ActiveRecord::RecordNotFound
      nil
    end

    private

    # Only the fighters, those with a place in the order: a hidden token or a player without a token on the map is not
    # in it; after the last one, the first again, in the next round. A reinforcement whose roll is awaited never takes
    # the turn: it plays once rolled, at the place its roll gives it
    def move_on(turn_by_turn, leaving: nil)
      fighters = Order.new(@game_table).fighters.to_a
      index = fighters.index(turn_by_turn.current_board_token)
      ready = fighters - [leaving] - AwaitedInitiative.new(@game_table).tokens
      following = index && fighters.drop(index + 1).find { |fighter| ready.include?(fighter) }
      return turn_by_turn.update!(current_board_token: following) if following

      next_round = index && ready.any? ? 1 : 0
      turn_by_turn.update!(current_board_token: ready.first, round: turn_by_turn.round + next_round)
    end
  end
end
