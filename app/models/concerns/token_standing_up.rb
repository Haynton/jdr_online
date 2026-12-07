# Prone is left by moving: standing up spends half the speed on its turn (left_by_moving_for, SRD 5.2.1)
module TokenStandingUp
  extend ActiveSupport::Concern

  # What is left of its moves on its turn once it stands up
  def cells_left_to_walk
    left = remaining_cells
    cost = standing_up_cost
    left && cost ? [left - cost, 0].max : left
  end

  private

  # Whether it may move. The character locked after the token (the order of the attacks)
  def leave_the_condition_left_by_moving(spending:)
    condition = character.condition_left_by_moving
    return true unless condition

    cost = standing_up_cost if spending
    return false if cost && cost > remaining_cells

    update!(movement_spent: movement_spent + cost) if cost
    character.lock!.remove_condition(condition["key"])
    character.save!
  end

  def standing_up_cost
    condition = character.condition_left_by_moving
    (speed_cells.to_i * condition["left_by_moving_for"].to_d).ceil if condition && speed_cells
  end
end
