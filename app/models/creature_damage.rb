# The damage of an attack of a creature, read in its text (« 1d6+2 perforants », « 2d8+5 de tonnerre », « 1d4−1
# perforants », « 1d6, puis tient sa proie »): the dice the server rolls, then the rest of the text as it is written
# (its kind, an effect). The bestiary writes its damage as a text: until a type of field for dice (see « Plus tard »
# in CLAUDE.md), the dice are read at its start. nil when the text starts with no dice the server rolls (« 1
# tranchant », a fixed damage), and the quick sheet then offers no button. A damage of a second type follows the
# first after « + » (« 1d10+8 tranchants + 2d4 feu », as the bestiary writes « plus 5 (2d4) dégâts de feu »)
class CreatureDamage
  Dice = Data.define(:count, :sides, :bonus, :kind)

  # The minus of a typeset text (−) counts as a minus
  PATTERN = /\A\s*(?<count>\d+)d(?<sides>\d+)\s*(?:(?<sign>[+\-−])\s*(?<bonus>\d+))?\s*,?\s*(?<kind>.*)\z/m

  # Before another damage of the text: « + » and its dice
  EXTRA_SEPARATOR = /\s+\+\s+(?=\d+d\d+)/

  # Every damage of the text, the first one first; empty when the first one is not rolled
  def self.parts(text)
    first, *extras = text.to_s.split(EXTRA_SEPARATOR)
    dice = parse(first)
    return [] unless dice

    [dice, *extras.filter_map { |extra| parse(extra) }]
  end

  def self.parse(text)
    match = PATTERN.match(text.to_s)
    return unless match

    bonus = match[:bonus].to_i * (match[:sign] == "+" ? 1 : -1)
    dice = Dice.new(count: match[:count].to_i, sides: match[:sides].to_i, bonus:, kind: match[:kind].strip)
    dice if rollable?(dice)
  end

  def self.rollable?(dice)
    DiceRolls::Roller::SIDES.include?(dice.sides) && DiceRolls::Roller::COUNTS.cover?(dice.count) &&
      DiceRolls::Roller::BONUSES.cover?(dice.bonus)
  end
end
