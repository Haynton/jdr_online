module FeedUndos
  # A weapon attack undone by the game master (TurnAttacks::WeaponAttack, decision of 4 December): the target gets
  # back the hit points and the temporary hit points it really lost (kept on the line), the attacker the action of
  # the turn it spent, if it is still spent. A token removed since is left out. The attacker and the target are locked
  # in the order of the attack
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

    # An attack of the action takes back only its own count (Extra Attack)
    def give_back_the_action(attacker)
      counted = attacker && @params["turn_action"] == attacker.attack_turn_action && attacker.attacks_made.positive?
      counted ? attacker.take_back_an_attack : super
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
