# A condition a fighter leaves by moving (left_by_moving_for, SRD 5.2.1: prone, standing up costs half the speed):
# its first move leaves it, spending that part of its speed on its turn; with less left, it may not move. Read by
# TokenMovement#walk_and_stop
module TokenStandingUp
  extend ActiveSupport::Concern

  private

  # Whether it may move. The character locked after the token (the order of the attacks)
  def leave_the_condition_left_by_moving(spending:)
    condition = character.condition_left_by_moving
    return true unless condition

    cost = (speed_cells.to_i * condition["left_by_moving_for"].to_d).ceil if spending && speed_cells
    return false if cost && cost > remaining_cells

    update!(movement_spent: movement_spent + cost) if cost
    character.lock!.remove_condition(condition["key"])
    character.save!
  end
end
