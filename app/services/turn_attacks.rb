# The weapon attacks of the game room (TurnAttacks::WeaponAttack, Targets, Reach)
module TurnAttacks
  # A weapon as it strikes in melee alone, its range left out: an attack of opportunity with a dagger strikes within
  # its reach, never thrown (decision of Anthony, 5 December)
  def self.in_melee_only(line)
    line.except("range_normal", "range_long")
  end
end
