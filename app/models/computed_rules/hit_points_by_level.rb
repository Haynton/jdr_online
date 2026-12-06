module ComputedRules
  # At level 1, the highest roll of the hit die of the class (class_from) plus the modifier of based_on
  # (Constitution); then at each level typed in level_from, the average of the die (half plus one) plus that modifier,
  # or, when the hit dice were rolled (HitPointMethods::Roll, reader.hit_point_rolls), each roll plus that modifier,
  # at least 1 a level (nil in the rolls: a level gained with the average, LevelUp); nothing while a roll the table
  # imposes is still to make. Each level after the first with the die of the class it was taken in (multiclassing,
  # reader.level_class_effects). Plus, at each level, the points the options of that class add
  # (hit_points_per_level: the draconic resilience), and the number typed in bonus_from (the adjustment the game
  # master gives in play, a curse or a blessing: game_master_adjusts), never under 1. A plain number, kept as a text
  # ("8", not "+8"). Nothing until the class and the ability are known
  class HitPointsByLevel < Base
    KEY = "hit_points_by_level".freeze
    REQUIRED_PARAMETERS = %w[based_on level_from class_from].freeze
    READS_HIT_DIE = true

    def value(field, reader)
      sides = reader.class_effects(field["class_from"])["hit_die"]
      modifier = reader.modifier(field["based_on"])
      return unless sides && modifier
      return if reader.hit_point_rolls == HitPointMethods::Roll::NOT_ROLLED

      levels = 1..reader.typed_level(field["level_from"])
      points = sides + modifier + later_levels_points(field, reader, sides, modifier, levels)
      points += levels.sum { |level| effects_at(field, reader, level)["hit_points_per_level"].to_i }
      [points + reader.typed_number(field["bonus_from"]), 1].max.to_s
    end

    private

    def later_levels_points(field, reader, sides, modifier, levels)
      rolls = reader.hit_point_rolls
      levels.drop(1).each_with_index.sum do |level, index|
        die = effects_at(field, reader, level)["hit_die"] || sides
        [(rolls&.dig(index) || ((die / 2) + 1)) + modifier, 1].max
      end
    end

    def effects_at(field, reader, level)
      reader.level_class_effects(field["class_from"], level)
    end
  end
end
