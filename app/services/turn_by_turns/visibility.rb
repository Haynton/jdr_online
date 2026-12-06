module TurnByTurns
  # A token of the board shown, hidden, put or taken away while a turn by turn goes on (decisions of 30 November):
  # shown during the turns, it joins as a reinforcement; shown during the preparation, it takes its place but the
  # players see it only at « Prêt » (Ready); hidden or taken away, it leaves the order, the turn passing on if it was
  # its turn
  class Visibility
    HIDDEN_VALUES = { true => true, "true" => true, false => false, "false" => false }.freeze

    # Tokens about to be deleted together: those in the order leave it first, the one whose turn it is last, so that
    # the turn passes once, to a fighter who stays (or to nobody, the round unchanged). Gives them
    def self.leave_all(tokens)
      fighters = tokens.select(&:turn_position)
      table_id = fighters.first&.game_map&.game_table_id
      current_id = TurnByTurn.where(game_table_id: table_id).pick(:current_board_token_id)
      others, current = fighters.partition { |token| token.id != current_id }
      (others + current).each { |token| new(token).leave }
    end

    def initialize(token, random: Random.new)
      @token = token
      @game_table = token.game_map.game_table
      @random = random
    end

    def rolled?
      @rolled == true
    end

    # A player's character which joined a turn by turn with initiative: its player rolls, in their window
    def awaits_roll?
      @awaited == true
    end

    # Only a clear answer: an empty or unknown value is refused (false), never taken for « shown »
    def change(hidden:)
      return false unless HIDDEN_VALUES.key?(hidden)

      HIDDEN_VALUES[hidden] ? hide : show
    end

    def show
      under_the_lock do
        next @token.update(hidden: false) unless fight_on_the_board?

        join_the_order unless @token.turn_position
        @turn_by_turn.preparing? || @token.update(hidden: false)
      end
    end

    def hide
      under_the_lock do
        leave_the_order
        @token.update(hidden: true)
      end
    end

    # A token put during a turn by turn and shown at once (a player's character) joins as a reinforcement
    def put
      under_the_lock { join_the_order if fight_on_the_board? && !@token.hidden? }
    end

    def leave
      under_the_lock { leave_the_order }
    end

    # A fighter back on its feet (healed, an undo) joins again as a reinforcement, when it is shown and out of the order
    def rejoin
      under_the_lock { join_the_order if fight_on_the_board? && !@token.hidden? && @token.reload.turn_position.nil? }
    end

    private

    # Each change decides on the turn by turn read under its lock: « Prêt » or its end from another tab cannot slip
    # between the reading and the change. Read from the database, not from the table in memory: in one save of the map
    # editor, each token sees the turn as the one before left it (moved on by NextTurn#pass_over)
    def under_the_lock(&)
      TurnByTurn.transaction do
        @turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
        yield
      end
    end

    def leave_the_order
      return unless fight_on_the_board? && @token.turn_position

      roll_awaited = roll_awaited?
      NextTurn.new(@game_table).pass_over(@token) if @turn_by_turn.running?
      Order.new(@game_table).remove(@token)
      tell_the_player if roll_awaited
    end

    # Read before it leaves the order, which clears its initiative
    def roll_awaited?
      @turn_by_turn.with_initiative && @token.character.pc? && @token.initiative.nil?
    end

    def fight_on_the_board?
      @turn_by_turn.present? && @token.game_map_id == @game_table.board_game_map_id
    end

    # Without a roll (no initiative, or its rule gone from the template since), right after the one whose turn it is
    def join_the_order
      order = Order.new(@game_table)
      return await_the_players_roll(order) if players_roll?

      current = @turn_by_turn.current_board_token if @turn_by_turn.running?
      initiative = TokenInitiative.new(@game_table, random: @random).roll(@token) if @turn_by_turn.with_initiative
      return order.place_after(@token, current) unless initiative

      @token.update_columns(initiative:)
      @rolled = true
      order.place_by_roll(@token, after: current)
    end

    def players_roll?
      @token.character.pc? && AwaitedInitiative.new(@game_table).awaiting_rolls?
    end

    # At the end of the order, like the other players awaited: its roll slips it to its place
    def await_the_players_roll(order)
      @awaited = true
      order.place_after(@token, nil)
      tell_the_player
    end

    # Once saved, the window of the roll opens for its player, or closes when the roll is no longer awaited; never
    # if the change is rolled back
    def tell_the_player
      participation = @token.character.participation
      ActiveRecord.after_all_transactions_commit { InitiativePromptsSender.new(@game_table).to(participation) }
    end
  end
end
