// ComputedRules::HitPointsByLevel: at level 1 the highest roll of the hit die of the class plus the modifier of
// basedOn, then at each level the average of the die (half plus one) plus that modifier, or, when the hit dice were
// rolled (reader.hitPointRolls, null otherwise), each roll plus that modifier, at least 1 a level (a level gained with
// the average in a list of rolls is null: the average). Each level after the first with the die of the class it was
// taken in (multiclassing, reader.levelClassEffects; the class chosen when the page has none). A plain number, as a
// text. Plus, at each level, the points the options of that class add (hit_points_per_level: the draconic resilience)
export default function hitPointsByLevel({ basedOn, levelFrom, classFrom }, reader) {
  const sides = reader.classEffects(classFrom).hit_die
  const modifier = reader.modifier(basedOn)
  if (!sides || modifier === null) return null

  const levels = Array.from({ length: reader.typedLevel(levelFrom) }, (_, index) => index + 1)
  const effectsAt = (level) => reader.levelClassEffects?.(classFrom, level) ?? reader.classEffects(classFrom)
  const rolls = reader.hitPointRolls?.() ?? null
  const laterPoints = levels.slice(1).reduce((total, level, index) => {
    const die = effectsAt(level).hit_die ?? sides
    return total + Math.max((rolls?.[index] ?? Math.floor(die / 2) + 1) + modifier, 1)
  }, 0)
  const pointsPerLevel = levels.reduce((total, level) => total + (effectsAt(level).hit_points_per_level ?? 0), 0)
  return `${sides + modifier + laterPoints + pointsPerLevel}`
}
