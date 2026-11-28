# The magic items and the gold more of a character created above level 1, at the step of the equipment
# (CharacterHigherLevelEquipment): what its level gives, and one list per place
module CharacterSheets
  module MagicItemChoicesHelper
    SCOPE = "game_tables.character_steps.magic_item_choices".freeze
    # The pick of a place, read as a value in gold (the look of the picks of the equipment), the width of its cell
    PICK_CLASSES = %w[
      w-full cursor-pointer appearance-none truncate rounded-md border-0 bg-transparent py-0.5 pr-5 pl-0 text-left
      text-sm font-semibold text-brass hover:bg-surface focus:bg-surface-raised focus:outline-none
      aria-invalid:bg-error-bg aria-invalid:pl-1.5 aria-invalid:text-error-ink
    ].join(" ").freeze

    # « + 500 pièces d'or et 1d10 × 25 pièces d'or, lancées quand vous terminez votre personnage. », nil without gold
    def higher_level_gold_text(tier)
      fixed = tier["gold"].to_i
      roll = tier["gold_roll"]
      return if fixed.zero? && roll.nil?

      rolled = roll && t("#{SCOPE}.gold_roll", dice: roll["dice"], sides: roll["sides"],
                                               multiplier: number_with_delimiter(roll["multiplier"]))
      return t("#{SCOPE}.gold_fixed", amount: number_with_delimiter(fixed)) unless rolled
      return t("#{SCOPE}.gold_rolled_only", roll: rolled) if fixed.zero?

      t("#{SCOPE}.gold", amount: number_with_delimiter(fixed), roll: rolled)
    end

    # The rarity of the place, numbered when its tier gives several of it (« Peu commune 2 »)
    def magic_item_place_label(character, place, places)
      rarity = character.magic_item_rarity_label(place.rarity)
      several = places.count { |other| other.rarity == place.rarity } > 1
      several ? t("#{SCOPE}.numbered_place", rarity: rarity, number: place.number) : rarity
    end

    # The names of the magic items picked, for the summary
    def starting_magic_item_names(character)
      character.magic_item_places.filter_map do |place|
        value = character.starting_magic_items.to_h[place.key]
        character.magic_item_choices(place.rarity).find { |choice| choice.value == value }&.name
      end
    end

    def magic_item_options(character, place)
      choices = character.magic_item_choices(place.rarity).map { |choice| [choice.name, choice.value] }
      options_for_select(choices, character.starting_magic_items.to_h[place.key])
    end
  end
end
