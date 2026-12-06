// ComputedRules::FeatureSaveDc: 8 + the proficiency + the modifier of the ability the class names for the save DC of
// its features (feature_save_dc), from the level it says; a plain number kept as a text ("13"). Nothing for a class
// without one, below that level, or until the ability has a score
const featureSaveDc = ({ classFrom, proficiency, levelFrom }, reader) => {
  const saveDc = reader.classEffects(classFrom).feature_save_dc
  if (!saveDc || reader.typedLevel(levelFrom) < (saveDc.level ?? 1)) return null

  const modifier = reader.modifier(saveDc.ability)
  return modifier === null ? null : `${8 + reader.proficiency(proficiency) + modifier}`
}

export default featureSaveDc
