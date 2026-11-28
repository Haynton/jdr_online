# The armour class without armour of a player's character that multiclasses (decision of 28 November, SRD 5.2.1: with
# several ways of working out its armour class, it benefits from only one at a time): when two of its classes give an
# unarmored defense (the Monk and the Draconic Sorcerer), its player picks the class it keeps it from
# (unarmored_defense_from), in the panel « Ma fiche » of the game room; the first one that gives it otherwise. Read by
# the rule worn_armor_class (ComputedRules::WornArmorClass, through CharacterSheets::PlayState)
module CharacterUnarmoredDefense
  extend ActiveSupport::Concern

  UNARMORED_EFFECT = "unarmored_defense".freeze

  # Its classes that give one, with their effects (their subclass comprised: CharacterSheets::ClassLevels)
  def unarmored_defense_sources
    return [] unless pc? && game_table

    class_levels.entries.select { |entry| entry.effects.key?(UNARMORED_EFFECT) }
  end

  # The player has a choice to make only with two of them
  def chooses_unarmored_defense?
    unarmored_defense_sources.size > 1
  end

  # The class it keeps it from now: the one picked, or the first one
  def unarmored_defense_source
    sources = unarmored_defense_sources
    sources.find { |entry| entry.option == unarmored_defense_from } || sources.first
  end

  # The effects the rule reads, nil for a character of one class (the rule reads its class, as before)
  def unarmored_effects
    return unless pc? && game_table && class_levels.multiclassed?

    unarmored_defense_source&.effects || {}
  end

  # The class picked, nil for a class that gives none (not saved here)
  def choose_unarmored_defense(option)
    return unless unarmored_defense_sources.any? { |entry| entry.option == option }

    self.unarmored_defense_from = option
  end
end
