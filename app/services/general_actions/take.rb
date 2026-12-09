module GeneralActions
  # A general action a player takes on their turn, from the template or improvised: spends its action of the turn (if
  # it names one) and a use of its resource (if it names one: Second Wind, Action Surge), gives its condition
  # (« Esquiver ») and does its effect. Under the lock of the turn by turn, then of the token
  class Take
    class Refused < StandardError; end

    IMPROVISED = "improvised".freeze
    TEXT_MAX_LENGTH = 200

    def initialize(token, choice, text = nil, random: Random.new)
      @token = token
      @random = random
      @choice = choice.to_s
      @text = text.to_s.squish
      @game_table = token.character.game_table
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        action = chosen_action or raise Refused
        spend(action["turn_action"])
        resource = spend_a_use(action["resource"])
        done = GeneralActionEffects.find(action["effect"])&.apply(@token, action, resource, random: @random)
        give_the_condition(action["condition"])
        record(action, done.to_h)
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
      return unless key
      raise Refused if @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    # The resource as it was before this use (its level reads the healing of Second Wind)
    def spend_a_use(key)
      return unless key

      character = @token.character.lock!
      resource = character.resource(key) or raise Refused
      raise Refused if character.change_resource(resource, 1)

      character.save!
      resource
    end

    def record(action, done)
      return record_improvised if @choice == IMPROVISED

      healed = done["healed"]&.first
      event_key = healed ? "general_action_healed" : "general_action_taken"
      ChatMessage.record_event(@game_table, event_key, **undo_details(action), **done.symbolize_keys,
                               fighter: @token.displayed_name, action: action["label"],
                               hit_points: healed&.fetch("hit_points_healed"), notation: healed&.fetch("notation"))
    end

    def record_improvised
      ChatMessage.record_event(@game_table, "improvised_action_taken", **undo_details(@game_table.improvised_action),
                               fighter: @token.displayed_name, text: @text)
    end

    # What the game master needs to undo it from the feed (FeedUndos::GeneralAction)
    def undo_details(action)
      { fighter_token_id: @token.id, turn_action: action["turn_action"], effect: action["effect"],
        condition: action["condition"], resource: action["resource"] }.compact
    end
  end
end
