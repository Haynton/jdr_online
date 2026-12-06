# The weapon attacks of the game room (TurnAttacks::WeaponAttack, Targets, Reach)
module TurnAttacks
  # A weapon as it strikes in melee alone, its range left out: an attack of opportunity with a dagger strikes within
  # its reach, never thrown (decision of Anthony, 5 December)
  def self.in_melee_only(line)
    line.except("range_normal", "range_long")
  end

  # The damage of a line of a weapon for an outcome (:hit, :critical, :missed): its dice twice on a critical hit, none
  # under the minimum of its line (Great Weapon Fighting); a damage without dice (an unarmed strike: damage_flat), as
  # it is; nil when it missed or for a damage without dice to roll
  def self.roll_weapon_damage(line, outcome, random:)
    return if outcome == :missed

    dice = CreatureDamage.parse(line["damage"])
    return flat_damage(line["damage_flat"]) if dice.nil? && line["damage_flat"]
    return if dice.nil?

    count = outcome == :critical ? dice.count * 2 : dice.count
    rolled = DiceRolls::Roller.new(count:, sides: dice.sides, bonus: dice.bonus, random:).call
    with_die_minimum(rolled, line["damage_die_minimum"])
  end

  # The damage taken, its dice (none for a damage without: flat_damage), and what was rolled when a defense changed it
  # (the feed says it: GameRoomChatHelper)
  def self.damage_params(damage, defended)
    rolled = damage&.count&.positive?
    taken = { damage: defended.total, damage_roll: ({ notation: damage.notation, dice: damage.dice } if rolled),
              flat_damage: (true if damage && !rolled) }
    return taken.compact if defended.defenses.empty?

    taken.merge(defenses: defended.defenses, rolled_damage: damage.total)
  end

  # A damage without a die, in the form of a roll
  def self.flat_damage(total)
    DiceRolls::Roller::Result.new(count: 0, sides: 0, bonus: total, mode_key: nil, dice: [], kept: [], total:)
  end

  # A roll of damage whose dice never count under minimum (Great Weapon Fighting: a 1 or a 2 counts 3), as it was
  # without one
  def self.with_die_minimum(result, minimum)
    return result unless minimum

    counted = result.kept.map { |die| [die, minimum].max }
    result.with(dice: counted, kept: counted, total: counted.sum + result.bonus)
  end
end
