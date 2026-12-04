module FeedUndos
  # A weapon attack undone by the game master (TurnAttacks::WeaponAttack, decision of 4 December): the target gets
  # back the hit points it really lost (hit_points_taken, kept on the line), the attacker the action of the turn it
  # spent, if it is still spent. A token removed since is left out. The attacker and the target are locked in the
  # order of the attack
  class WeaponAttack < Base
    EVENT_KEYS = TurnAttacks::WeaponAttack::EVENT_KEYS.values.freeze
    SCOPE = "game_rooms.chat.undo.weapon_attack".freeze

    # The hit points given back, when it took some
    def self.question(line)
      params = line.event_params
      key = params["hit_points_taken"].to_i.positive? ? "hit" : "missed"
      ["#{SCOPE}.#{key}", params.slice("attacker", "target", "hit_points_taken").symbolize_keys]
    end

    private

    def put_back
      attacker = locked_token("attacker_token_id")
      target = locked_token("target_token_id")
      undo_the_line
      give_back_the_action(attacker)
      Result.new(fighter: attacker, target: give_back_the_hit_points(target))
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
