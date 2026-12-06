// ComputedRules::FeatureSaveDc: 8 + the proficiency + the modifier of the ability the class names for the save DC of
// its features (feature_save_dc), from the level in that class it says (multiclassed: the first class, in the order
// taken, that reaches it; the page knows the first class alone); a plain number kept as a text ("13"). Nothing for a
// class without one, below that level, or until the ability has a score
const classSaveDc = ({ classFrom, levelFrom }, reader) => {
  const levelsByClass = new Map()
  for (let level = 1; level <= reader.typedLevel(levelFrom); level++) {
    const taken = reader.classTakenAt?.(classFrom, level) ?? classFrom
    levelsByClass.set(taken, [...(levelsByClass.get(taken) ?? []), level])
  }
  const reached = [...levelsByClass.values()].map((levels) => {
    const effects = reader.levelClassEffects?.(classFrom, levels[0]) ?? reader.classEffects(classFrom)
    return { saveDc: effects.feature_save_dc, count: levels.length }
  }).find(({ saveDc, count }) => saveDc && count >= (saveDc.level ?? 1))
  return reached?.saveDc ?? null
}

const featureSaveDc = ({ classFrom, proficiency, levelFrom }, reader) => {
  const saveDc = classSaveDc({ classFrom, levelFrom }, reader)
  if (!saveDc) return null

  const modifier = reader.modifier(saveDc.ability)
  return modifier === null ? null : `${8 + reader.proficiency(proficiency) + modifier}`
}

export default featureSaveDc
