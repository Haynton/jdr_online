# The conditions of a fighter of the game room (decision of Anthony, 2 December: saved, like its hit points): the keys
# of the conditions of the template (game_table.conditions: « blinded », « prone »), in the order they were added. On
# the character, of a player or of the game master (BoardToken#conditions_holder). A key the template does not declare
# is refused; one already there is not added twice. What a condition keeps besides its key (Anthony's bug 11 of
# 6 December, condition_details: { "frightened" => { "source_id" => 12 }, "exhaustion" => { "level" => 3 } }), only
# where the template declares it: the character of the table that frightens or grapples it (has_source), its level
# (levels), what its levels take from the d20 and from the speed (per_level)
module FighterConditions
  extend ActiveSupport::Concern

  included do
    validate :conditions_of_the_template
    validate :details_of_the_template
  end

  # source_id: the character of the table that gives it, on a condition that has one (checked on saving)
  def add_condition(key, source_id: nil)
    self.conditions = conditions + [key] unless conditions.include?(key)
    change_detail(key, "source_id" => source_id.to_i) if source_id.present?
  end

  def remove_condition(key)
    self.conditions = conditions - [key]
    self.condition_details = condition_details.except(key)
  end

  # One level up or down (step: 1 or -1), never above the levels of the template; under 1, the condition is removed
  def change_condition_level(key, step)
    return unless conditions.include?(key)

    level = condition_level(key) + step
    return remove_condition(key) if level < 1

    change_detail(key, "level" => [level, declared_condition(key)&.dig("levels").to_i].min)
  end

  def condition_level(key)
    condition_details.dig(key, "level") || 1
  end

  def condition_source_id(key)
    condition_details.dig(key, "source_id")
  end

  # The conditions of the template it has (key, label, description), for its chips, with their level and the name of
  # their source (level, source_name) where they have them
  def condition_entries
    declared = conditions_game_table.conditions.index_by { |condition| condition["key"] }
    conditions.filter_map { |key| declared[key]&.merge(entry_details(key, declared[key])) }
  end

  # What the levels of its conditions take from its d20 tests (exhaustion: 2 a level)
  def d20_penalty_of_conditions
    penalty_of_levels("d20_penalty").to_i
  end

  # What they take from its speed, in the unit of the grid (exhaustion: a cell a level)
  def speed_lost_to_conditions
    penalty_of_levels("speed_penalty")
  end

  # Held in place by one of its conditions (stops_movement: grappled, restrained): its speed is 0
  def held_in_place_by_conditions? = held_conditions.any? { |condition| condition["stops_movement"] }

  # The condition a move leaves for a part of its speed (left_by_moving_for: prone, half), nil without one
  def condition_left_by_moving
    held_conditions.find { |condition| condition["left_by_moving_for"] }
  end

  # Its speed shown less what its conditions take, never under 0; any other field, or without a loss, as it is
  def value_slowed_by_conditions(field, value)
    return value if value.nil? || !slowed_by_conditions?(field)

    left = speed_left_by_conditions(value.to_d)
    left == left.to_i ? left.to_i : left.to_f
  end

  # A speed less what its conditions take, never under 0; 0 while one holds it in place
  def speed_left_by_conditions(speed)
    held_in_place_by_conditions? ? 0 : [speed - speed_lost_to_conditions.to_d, 0].max
  end

  # The field of the speed the grid reads (speed_from, npc_speed_from), while its conditions take from it
  def slowed_by_conditions?(field)
    grid = conditions_game_table.grid
    (speed_lost_to_conditions.positive? || held_in_place_by_conditions?) &&
      field["key"] == grid[pc? ? "speed_from" : "npc_speed_from"]
  end

  # The conditions that take from its d20, with their level (« Épuisement 2 »)
  def d20_penalty_labels
    leveled_conditions("d20_penalty").map { |condition| "#{condition['label']} #{condition_level(condition['key'])}" }
  end

  private

  # The table whose template declares the conditions
  def conditions_game_table
    game_table
  end

  def declared_condition(key)
    conditions_game_table.conditions.find { |condition| condition["key"] == key }
  end

  def change_detail(key, values)
    self.condition_details = condition_details.merge(key => condition_details.fetch(key, {}).merge(values))
  end

  def entry_details(key, condition)
    source_id = condition_source_id(key)
    { "level" => (condition_level(key) if condition["levels"]),
      "source_name" => (conditions_game_table.characters.find_by(id: source_id)&.name if source_id) }.compact
  end

  def held_conditions
    conditions_game_table.conditions.select { |condition| conditions.include?(condition["key"]) }
  end

  def leveled_conditions(penalty)
    held_conditions.select { |condition| condition.dig("per_level", penalty) }
  end

  def penalty_of_levels(penalty)
    leveled_conditions(penalty).sum do |condition|
      condition.dig("per_level", penalty) * condition_level(condition["key"])
    end
  end

  def conditions_of_the_template
    return if conditions.blank?

    keys = conditions_game_table.conditions.pluck("key")
    errors.add(:conditions, :inclusion) unless (conditions - keys).empty?
  end

  # Only for a condition it has, and only what the template declares of it: a source of the table, a level it has
  def details_of_the_template
    return if condition_details.blank?

    valid = condition_details.all? do |key, details|
      conditions.include?(key) && details.is_a?(Hash) && valid_details?(declared_condition(key).to_h, details)
    end
    errors.add(:conditions, :invalid) unless valid
  end

  def valid_details?(condition, details)
    source_id, level = details.values_at("source_id", "level")
    (details.keys - %w[source_id level]).empty? &&
      (source_id.nil? || (condition["has_source"] && conditions_game_table.characters.exists?(id: source_id))) &&
      (level.nil? || (level.is_a?(Integer) && (1..condition["levels"].to_i).cover?(level)))
  end
end
