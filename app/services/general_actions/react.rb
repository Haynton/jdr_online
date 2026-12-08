module GeneralActions
  # A reaction a player describes in their own words while another fighter plays (« Autre réaction » of the window
  # « Réaction »): spends the action of the turn the template names (improvised_reaction) and puts the words in the
  # feed, for the game master to decide what follows. Under the lock of the turn by turn, then of the token
  class React
    class Refused < StandardError; end

    def initialize(token, text)
      @token = token
      @text = text.to_s.squish
      @game_table = token.character.game_table
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        reaction = @game_table.improvised_reaction or raise Refused
        raise Refused if @text.empty? || @text.length > Take::TEXT_MAX_LENGTH

        spend(reaction["turn_action"])
        record(reaction)
      end
    end

    private

    def lock_the_turn
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @token.lock!
      raise Refused unless turn_by_turn&.running? && turn_by_turn.current_board_token_id != @token.id
    end

    def spend(key)
      raise Refused if @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    # The game master undoes it from the feed as an improvised action (FeedUndos::GeneralAction)
    def record(reaction)
      ChatMessage.record_event(@game_table, "improvised_reaction_taken",
                               fighter_token_id: @token.id, turn_action: reaction["turn_action"],
                               fighter: @token.displayed_name, text: @text)
    end
  end
end
