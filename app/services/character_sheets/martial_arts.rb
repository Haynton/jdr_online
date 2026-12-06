module CharacterSheets
  # The Martial Arts of a player's character (ChoiceEffects::MartialArts: the monk, Anthony's bug 11 of 6 December),
  # read by WeaponAttacks: the class that has them, at its own level (the level of the character in a template without
  # multiclassing: class_effects), without armour nor shield equipped; a weapon of their list (by its training or its
  # kind), in melee
  class MartialArts
    def initialize(character, equipped_items, class_effects:)
      entry = character.class_levels.entries.find { |class_entry| class_entry.effects["martial_arts"] }
      @settings = entry ? entry.effects["martial_arts"] : class_effects["martial_arts"]
      @level = entry ? entry.level : character.current_level
      @unarmored = equipped_items.none? { |item| item.armor? || item.shield? }
    end

    def applies_to?(properties)
      return false unless @settings && @unarmored && !properties["ranged"]

      properties.values_at("training", "weapon_kind").compact.intersect?(@settings["weapons"])
    end

    # The ability it attacks with besides the melee one (Dexterity)
    def ability
      @settings["ability"]
    end

    # Its die in place of the dice of the weapon when bigger (a d6 for a dagger's d4), the dice of the weapon otherwise
    def dice_for(dice)
      sides = @settings["dice"][@level.to_i.clamp(1, @settings["dice"].size) - 1]
      weapon_die = CreatureDamage.parse(dice.to_s)
      return dice unless weapon_die&.count == 1 && weapon_die.sides < sides

      "1d#{sides}"
    end
  end
end
