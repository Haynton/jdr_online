# A condition a fighter leaves by moving (left_by_moving_for, SRD 5.2.1: prone, standing up costs half the speed):
# its first move leaves it, spending that part of its speed on its turn; with less left, it may not move. Read by
# TokenMovement#walk_and_stop, and by the zone the page draws on its turn (cells_left_to_walk)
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
