module GeneralActions
  # A general action a player takes on their turn from the window « Actions » (decisions of Anthony, 4 December): one
  # the template declares (character_fields.general_actions, by its key), or the improvised one, described in their own
  # words (improvised_action). It spends the action of the turn it names, does what its effect does (« Foncer »: the
  # speed once more, GeneralActionEffects), gives its fighter the condition it names (« Esquiver »: Esquive) and
  # writes its line in the feed; the game master applies the rest of the
  # rule. Under the lock of the turn by turn, then of the token (the order of TokenMovement): two clicks at once never
  # spend one action twice. Raises Refused when it may not be taken
  class Take
    class Refused < StandardError; end

    IMPROVISED = "improvised".freeze
    TEXT_MAX_LENGTH = 200

    def initialize(token, choice, text = nil)
      @token = token
      @choice = choice.to_s
      @text = text.to_s.squish
      @game_table = token.character.game_table
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        action = chosen_action or raise Refused
        spend(action["turn_action"])
        GeneralActionEffects.find(action["effect"])&.apply(@token)
        give_the_condition(action["condition"])
        record(action)
      end
    end

    private

    def lock_the_turn
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @token.lock!
      raise Refused unless turn_by_turn&.running? && turn_by_turn.current_board_token_id == @token.id
    end

    def give_the_condition(key)
      return unless key

      holder = @token.conditions_holder.lock!
      holder.add_condition(key)
      holder.save!
    end

    # The improvised one needs its words, at most TEXT_MAX_LENGTH
    def chosen_action
      return @game_table.general_actions.find { |action| action["key"] == @choice } unless @choice == IMPROVISED
      return if @text.empty? || @text.length > TEXT_MAX_LENGTH

      @game_table.improvised_action
    end

    def spend(key)
      raise Refused if @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    def record(action)
      return record_improvised if @choice == IMPROVISED

      ChatMessage.record_event(@game_table, "general_action_taken", **undo_details(action),
                               fighter: @token.displayed_name, action: action["label"])
    end

    def record_improvised
      ChatMessage.record_event(@game_table, "improvised_action_taken", **undo_details(@game_table.improvised_action),
                               fighter: @token.displayed_name, text: @text)
    end

    # What the game master needs to undo it from the feed (FeedUndos::GeneralAction)
    def undo_details(action)
      { fighter_token_id: @token.id, turn_action: action["turn_action"], effect: action["effect"],
        condition: action["condition"] }.compact
    end
  end
end
