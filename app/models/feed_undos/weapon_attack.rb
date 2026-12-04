module FeedUndos
  # A weapon attack undone by the game master (TurnAttacks::WeaponAttack, decision of 4 December): the target gets
  # back the hit points it really lost (hit_points_taken, kept on the line), the attacker the action of the turn it
  # spent, if it is still spent. A token removed since is left out. Under the lock of the turn by turn, then of the
  # attacker and of the target (the order of the attack), then of the line: two clicks at once never give back twice.
  # Raises Refused for a line already undone
  class WeaponAttack
    EVENT_KEYS = TurnAttacks::WeaponAttack::EVENT_KEYS.values.freeze

    Result = Data.define(:attacker, :target)
    # The question asked before (game_rooms/_chat_line): the hit points given back, when it took some
    QUESTION_KEYS = {
      hit: "game_rooms.chat.undo.weapon_attack_hit", missed: "game_rooms.chat.undo.weapon_attack_missed"
    }.freeze

    # The key of the question and its values
    def self.question(params)
      key = QUESTION_KEYS.fetch(params["hit_points_taken"].to_i.positive? ? :hit : :missed)
      [key, params.slice("attacker", "target", "hit_points_taken").symbolize_keys]
    end

    def initialize(line)
      @line = line
      @params = line.event_params
    end

    def call
      ActiveRecord::Base.transaction do
        TurnByTurn.lock.find_by(game_table_id: @line.game_table_id)
        attacker = locked_token("attacker_token_id")
        target = locked_token("target_token_id")
        undo_the_line
        Result.new(attacker: give_back_the_action(attacker), target: give_back_the_hit_points(target))
      end
    end

    private

    def locked_token(param)
      BoardToken.lock.find_by(id: @params[param])
    end

    def undo_the_line
      @line.lock!
      raise Refused if @line.undone?

      @line.update!(undone_at: Time.current)
    end

    def give_back_the_action(attacker)
      key = @params["turn_action"]
      attacker&.update!(turn_actions_spent: attacker.turn_actions_spent - [key]) if key
      attacker
    end

    def give_back_the_hit_points(target)
      taken = @params["hit_points_taken"].to_i
      return target if target.nil? || taken.zero?

      target.change_hit_points(taken)
      target.save_hit_points
      target
    end
  end
end
