# The weapon attacks of the game room (TurnAttacks::WeaponAttack, Targets, Reach)
module TurnAttacks
  # A weapon as it strikes in melee alone, its range left out: an attack of opportunity with a dagger strikes within
  # its reach, never thrown (decision of Anthony, 5 December)
  def self.in_melee_only(line)
    line.except("range_normal", "range_long")
  end

  # A roll of damage whose dice never count under minimum (Great Weapon Fighting: a 1 or a 2 counts 3), as it was
  # without one
  def self.with_die_minimum(result, minimum)
    return result unless minimum

    counted = result.kept.map { |die| [die, minimum].max }
    result.with(dice: counted, kept: counted, total: counted.sum + result.bonus)
  end
end
