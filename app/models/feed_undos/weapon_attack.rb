module FeedUndos
  # A weapon attack undone: the target gets back what it lost, the attacker its attack when made on the turn going on
  class WeaponAttack < Base
    EVENT_KEYS = TurnAttacks::WeaponAttack::EVENT_KEYS.values.freeze
    SCOPE = "game_rooms.chat.undo.weapon_attack".freeze

    # The hit points given back, when it took some
    def self.question(line)
      params = line.event_params
      ["#{SCOPE}.#{question_key(params)}",
       params.slice("attacker", "target", "hit_points_taken", "temporary_hit_points_taken").symbolize_keys]
    end

    def self.question_key(params)
      return "temporary" if params["temporary_hit_points_taken"].to_i.positive?

      params["hit_points_taken"].to_i.positive? ? "hit" : "missed"
    end

    private

    def put_back
      attacker = locked_token("attacker_token_id")
      target = locked_token("target_token_id")
      undo_the_line
      give_back_the_action(attacker)
      Result.new(fighter: attacker, target: give_back_the_hit_points(target))
    end

    # An attack of the action takes back only its own count (Extra Attack), and only on the turn it was made
    def give_back_the_action(attacker)
      return super unless attacker && @params["turn_action"] == attacker.attack_turn_action
      return false unless made_on_the_turn_going_on?(attacker)

      attacker.attacks_made.positive? ? attacker.take_back_an_attack : super
    end

    # A line written before it kept its round counts as one of the turn going on
    def made_on_the_turn_going_on?(attacker)
      return true unless @params.key?("round")

      turn_by_turn = TurnByTurn.find_by(game_table_id: @line.game_table_id)
      turn_by_turn&.round == @params["round"] && turn_by_turn.current_board_token_id == attacker.id
    end

    def give_back_the_hit_points(target)
      return target if target.nil?

      target.character.lock!
      target.change_hit_points(@params["hit_points_taken"].to_i)
      target.change_temporary_hit_points(@params["temporary_hit_points_taken"].to_i)
      target.save_hit_points
      target
    end
  end
end
