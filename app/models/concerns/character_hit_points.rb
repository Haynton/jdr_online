# How a character gets the hit points of the levels after the first (HitPointMethods): the way of its table, or, when
# the table leaves it to the player, the one they took (the first way of the template, the average, until they roll).
# Rolled once (decision), with the die of its class, and never again: each die keeps its rolls (rolls_by_die). A roll
# the table imposes is required to finish the character. Its maximum follows what it reads
module CharacterHitPoints
  extend ActiveSupport::Concern

  RULE = "hit_point_method".freeze

  included do
    validate :hit_dice_rolled, if: -> { pc? && ((complete? && status_changed?) || (checks_ability_method && going_on)) }
  end

  def hit_point_method_in_use
    table = game_table
    return table.rule_method_of(RULE, table.rule_choice(RULE)) unless table.players_choose?(RULE)

    table.rule_method_of(RULE, hit_point_method) || table.rule_methods(RULE).first
  end

  # The hit die of the class and how many to roll (one a level after the first), nil while nothing is to roll: no
  # class yet, level 1, or a template without the rule of the hit points
  def hit_dice_to_roll
    field = sheet_fields.find { |candidate| candidate["rule"] == ComputedRules::HitPointsByLevel::KEY }
    return unless field

    reader = CharacterSheets::SheetReader.new(fields: sheet_fields, sheet: sheet, level_thresholds: [], modifiers: {})
    sides = reader.class_effects(field["class_from"])["hit_die"]
    count = reader.typed_level(field["level_from"]) - 1
    { sides: sides, count: count } if sides && count.positive?
  end

  # The hit dice rolled with the die of the class, as many as its levels, nil otherwise: the average
  def kept_hit_point_rolls
    dice = hit_dice_to_roll
    return unless dice && rolling_hit_dice?

    rolled = rolls_by_die.fetch(dice[:sides].to_s, [])
    rolled.first(dice[:count]) if rolled.size >= dice[:count]
  end

  # What the rule of the hit points reads (CharacterSheets::Calculator): the rolls kept, the average (nil), or nothing
  # known while a roll the table imposes is still to make
  def hit_point_rolls_for_rules
    return HitPointMethods::Roll::NOT_ROLLED if hit_dice_roll_due?

    kept_hit_point_rolls
  end

  # The player may roll: dice to roll, not rolled yet, and a table that rolls or leaves it to them
  def may_roll_hit_dice?
    hit_dice_to_roll.present? && kept_hit_point_rolls.nil? &&
      (game_table.players_choose?(RULE) || rolling_hit_dice?)
  end

  # One roll of the hit die a level after the first (the server rolls, never the browser); under the player's choice,
  # rolling takes the way of the roll
  def roll_hit_dice(random: Random.new)
    dice = hit_dice_to_roll
    self.hit_point_method = HitPointMethods::Roll::KEY if game_table.players_choose?(RULE)
    rolled = rolls_by_die.fetch(dice[:sides].to_s, [])
    results = rolled + Array.new(dice[:count] - rolled.size) { random.rand(1..dice[:sides]) }
    self.hit_point_rolls = { "sides" => dice[:sides], "results" => results,
                             "by_die" => rolls_by_die.merge(dice[:sides].to_s => results) }
  end

  # The number the rule of the maximum adds (its bonus_from: max_hp_bonus in the fantasy template)
  def hit_point_bonus_key
    maximum_key = hit_points_field&.dig("initial_from")
    sheet_fields.find { |field| field["key"] == maximum_key }&.dig("bonus_from")
  end

  # The maximum of the hit points worked out again (their initial_from), once what it reads has changed: a level, the
  # Constitution, the adjustment of the game master (max_hp_bonus in the fantasy template); the current ones gain or
  # lose as much, from 0 to the new maximum. The points gained, 0 without a maximum worked out
  def follow_hit_point_maximum
    field = hit_points_field
    return 0 unless field&.dig("initial_from") && hit_points

    maximum = computed_sheet_values[:values][field["initial_from"]].to_i
    return 0 unless maximum.positive?

    gained = maximum - hit_points["max"]
    current = (hit_points["current"] + gained).clamp(0, maximum)
    write_sheet_value(field, { "current" => current, "max" => maximum })
    gained
  end

  private

  # Every roll made, by die ({ "6" => [1, 2], "10" => [7, 4] }); a level-up writes its die and results alone
  def rolls_by_die
    rolls = hit_point_rolls.to_h
    { rolls["sides"].to_s => rolls["results"] }.compact_blank.merge(rolls["by_die"].to_h)
  end

  def rolling_hit_dice?
    method = hit_point_method_in_use
    method.present? && HitPointMethods.find(method["type"])&.rolls_dice?
  end

  # A roll the table imposes, not made yet, on a character being made: one done keeps the average it was made with, when
  # the table changes its rule later
  def hit_dice_roll_due?
    status_in_database != "complete" && !game_table.players_choose?(RULE) && rolling_hit_dice? &&
      hit_dice_to_roll.present? && kept_hit_point_rolls.nil?
  end

  # A roll the table imposes is made before the player goes on from the abilities step, and before the character is done
  def hit_dice_rolled
    errors.add(:hit_point_rolls, :not_rolled) if hit_dice_roll_due?
  end
end
