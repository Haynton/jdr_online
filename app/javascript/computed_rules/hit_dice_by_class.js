// ComputedRules::HitDiceByClass: "3d8", one die per level, its sides the hit die of the class chosen; with
// multiclassing, each level with the die of its class (reader.levelClassEffects), the same sides together: "5d10 + 1d6"
export default function hitDiceByClass({ levelFrom, classFrom }, reader) {
  const sides = reader.classEffects(classFrom).hit_die
  if (!sides) return null

  const counts = new Map()
  for (let level = 1; level <= reader.typedLevel(levelFrom); level += 1) {
    const die = (reader.levelClassEffects?.(classFrom, level) ?? reader.classEffects(classFrom)).hit_die ?? sides
    counts.set(die, (counts.get(die) ?? 0) + 1)
  }
  return [...counts].map(([die, count]) => `${count}d${die}`).join(" + ")
}
