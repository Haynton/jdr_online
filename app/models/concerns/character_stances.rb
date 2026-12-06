# The stances of a player's character (decision of Anthony, 5 December: « interrupteur en rage sur la card du
# barbare »): what the template declares in character_fields.stances (the rage), each one spending a use of a resource
# of its class (resource) and, in a fight, an action of its turn (turn_action), and granting damage defenses while it
# lasts (damage_defenses, read by CharacterDamageDefenses) and a bonus to the damage of its weapon attacks made with
# one ability (weapon_damage_bonus, read by CharacterSheets::WeaponAttacks). One at a time, kept in the column
# stance; ended by hand, by a rest, or at 0 hit points as the concentration
module CharacterStances
  extend ActiveSupport::Concern

  # Those it may take: the stances whose resource it has at its level
  def stances
    return [] unless pc?

    game_table.stances.select { |declared| resource(declared["resource"]) }
  end

  def active_stance
    stance && game_table.stances.find { |declared| declared["key"] == stance }
  end

  # What its stance adds to the damage of a weapon attack made with this ability (the rage: +2 with Strength), at the
  # level of the class giving its resource (by_level); 0 without one
  def stance_damage_bonus(ability)
    bonus = active_stance&.dig("weapon_damage_bonus")
    return 0 unless bonus && bonus["ability"] == ability

    levels = bonus["by_level"]
    levels[resource(active_stance["resource"])&.level.to_i.clamp(1, levels.size) - 1]
  end

  # Why it cannot take it now, nil when it can: no use left, or, on its turn, the action of the turn it declares
  # already spent (the button greyed with the reason, game_rooms/vitals/_stance). The server still decides, on the
  # turn of another fighter too (GameTables::CharacterStancesController)
  def stance_refusal(declared)
    return :no_use_left unless resource(declared["resource"]).left.positive?

    :turn_action_spent if declared["turn_action"] && turn_token_now&.turn_action_spent?(declared["turn_action"])
  end

  # Its token whose turn it is, in a running fight; nil otherwise
  def turn_token_now
    turn_by_turn = game_table.turn_by_turn
    return unless turn_by_turn&.running?

    board_tokens.find_by(id: turn_by_turn.current_board_token_id)
  end

  # One use of its resource spent (not saved here); the error, nil once taken
  def take_stance(declared)
    return :already_in_a_stance if stance

    error = change_resource(resource(declared["resource"]), 1)
    self.stance = declared["key"] unless error
    error
  end

  # At 0 hit points, it can no longer hold it (the rage ends when its character falls): the stance ended, or nil
  def stance_ended_by_fall
    end_stance if stance && at_zero_hit_points?
  end

  # The stance it ended, nil when it had none
  def end_stance
    active_stance.tap { self.stance = nil }
  end
end
