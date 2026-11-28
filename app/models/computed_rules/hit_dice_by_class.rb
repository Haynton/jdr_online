module ComputedRules
  # One die per level typed in level_from, its sides the hit_die of the class chosen in class_from: "3d8" for a
  # cleric of level 3. With multiclassing, each level with the die of the class it was taken in, the dice of the same
  # sides together: "5d10 + 1d6". Nothing until a class of the list is chosen
  class HitDiceByClass < Base
    KEY = "hit_dice_by_class".freeze
    REQUIRED_PARAMETERS = %w[level_from class_from].freeze
    READS_HIT_DIE = true

    def value(field, reader)
      sides = reader.class_effects(field["class_from"])["hit_die"]
      return unless sides

      dice = (1..reader.typed_level(field["level_from"])).map do |level|
        reader.level_class_effects(field["class_from"], level)["hit_die"] || sides
      end
      dice.tally.map { |die, count| "#{count}d#{die}" }.join(" + ")
    end
  end
end
