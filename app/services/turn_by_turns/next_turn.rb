module TurnByTurns
  class NextTurn
    class NotRunning < StandardError; end

    # The characters of the players rolled for before the turn moved on; the characters whose conditions ended as
    # their turn started (ends_at_turn_start: Reckless Attack)
    attr_reader :rolled_characters, :characters_with_ended_conditions

    def initialize(game_table, random: Random.new)
      @game_table = game_table
      @random = random
      @rolled_characters = []
      @characters_with_ended_conditions = []
    end

    # from: the fighter whose turn it was on the page of the game master; a second click (the turn already moved on)
    # changes nothing. A reinforcement whose roll is awaited is rolled for first, by the server, and takes the place
    # its roll gives it (decision of Anthony, 2 December: « Lancer pour les joueurs » removed, the game master is never
    # stuck waiting). Read under the lock: a reinforcement joining at the same moment (Order, under the same lock) is
    # rolled for now or at the next turn. Read from the database: ended meanwhile, it is not running
    def call(from: nil)
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      raise NotRunning unless turn_by_turn&.running?

      turn_by_turn.with_lock do
        next if from.present? && turn_by_turn.current_board_token_id != from.to_i

        roll_for_awaited_players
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

    def roll_for_awaited_players
      return unless AwaitedInitiative.new(@game_table).any?

      @rolled_characters = PlayersInitiatives.new(@game_table, random: @random).call
    end

    # Only the fighters, those with a place in the order: a hidden token or a player without a token on the map is not
    # in it; after the last one, the first again, in the next round. A reinforcement whose roll is awaited never takes
    # the turn: it plays once rolled, at the place its roll gives it
    def move_on(turn_by_turn, leaving: nil)
      fighters = Order.new(@game_table).fighters.to_a
      index = fighters.index(turn_by_turn.current_board_token)
      ready = fighters - [leaving] - AwaitedInitiative.new(@game_table).tokens
      following = index && fighters.drop(index + 1).find { |fighter| ready.include?(fighter) }
      next_round = !following && index && ready.any? ? 1 : 0
      turn_by_turn.update!(current_board_token: following || ready.first, round: turn_by_turn.round + next_round)
      end_the_conditions_of(turn_by_turn.current_board_token)
    end

    # The conditions that last until the next turn of their fighter end as it starts
    def end_the_conditions_of(token)
      character = token&.conditions_holder
      ending = @game_table.conditions.select { |condition| condition["ends_at_turn_start"] }.pluck("key")
      return if character.nil? || !ending.intersect?(character.conditions)

      ending.each { |key| character.remove_condition(key) }
      character.save!
      @characters_with_ended_conditions << character
    end
  end
end
