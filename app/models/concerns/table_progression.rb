# How the characters of a table gain their levels (decision of 29 November, SRD 5.2.1): the way the game master picks
# at the step Settings among those of its template (ProgressionMethods, TableRules), the first one, the experience
# points, while nothing is picked. Either way, the game master gives the level; with the experience points, the
# characters count them and the game room says when a level is reached (CharacterExperience)
module TableProgression
  extend ActiveSupport::Concern

  def progression_method_choice
    rule_choice("progression_method")
  end

  def progression_method_choice=(type)
    pick_rule_method("progression_method", type)
  end

  # The way picked, as the template declares it ({ "type", "label", "help", "experience_from" }), or nil
  def progression_method
    rule_method_of("progression_method", progression_method_choice)
  end

  def counts_experience?
    method = progression_method
    method.present? && ProgressionMethods.find(method["type"])&.counts_experience?
  end

  # The points it takes to reach a level (level_thresholds of the template), nil beyond them
  def experience_for_level(level)
    level_thresholds.find { |threshold| threshold["level"] == level }&.dig("experience")
  end
end
