# The experience points of a player's character, when its table counts them (decision of 29 November, SRD 5.2.1;
# TableProgression#counts_experience?): kept in a column of their own (experience_points, not in the sheet: a table
# made before keeps its copy of the template and still counts them), given by the game master from its sheet in the
# game room (GameTables::ExperienceGiftsController). Once they reach the threshold of the next level
# (level_thresholds), the level is reached: the game master is told, and still gives it
# (GameTables::LevelGrantsController, decision of 29 November)
module CharacterExperience
  extend ActiveSupport::Concern

  # The most points a character may hold: far beyond the last threshold (355 000 in the SRD)
  EXPERIENCE_LIMIT = 10_000_000

  included do
    validates :experience_points, numericality: { only_integer: true, in: 0..EXPERIENCE_LIMIT }
  end

  def counts_experience?
    pc? && complete? && game_table.counts_experience?
  end

  # The name of the points, in the words of the template (« Points d'expérience »)
  def experience_label
    game_table.progression_method.to_h["points_label"]
  end

  # The points of the threshold of the next level, nil at the last level or without thresholds
  def experience_for_next_level
    game_table.experience_for_level(current_level + 1) if current_level < CharacterLevels::MAXIMUM_LEVEL
  end

  # Enough points for the next level, which the game master has not given yet
  def experience_level_reached?
    threshold = experience_for_next_level
    counts_experience? && level_up_to.nil? && threshold.present? && experience_points >= threshold
  end

  # Adds the points (not saved), never beyond the limit
  def give_experience(amount)
    self.experience_points = (experience_points + amount).clamp(0, EXPERIENCE_LIMIT)
  end
end
