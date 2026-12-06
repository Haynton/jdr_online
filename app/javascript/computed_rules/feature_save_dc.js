// Twin of ComputedRules::FeatureSaveDc; a page without classTakenAt counts every level in the first class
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
