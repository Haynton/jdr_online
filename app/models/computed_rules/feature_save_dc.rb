module ComputedRules
  # The save DC of the features of the class chosen in class_from (decision of Anthony, 6 December: « la DD des
  # capacités »): 8 + the proficiency + the modifier of the ability its effect feature_save_dc names
  # (ChoiceEffects::FeatureSaveDc), from the level in that class it says (multiclassed: the first class, in the order
  # taken, that reaches it). A plain number kept as a text, like the spell save DC ("13"). Nothing for a class
  # without one, below that level, or until the ability has a score
  class FeatureSaveDc < Base
    KEY = "feature_save_dc".freeze
    REQUIRED_PARAMETERS = %w[class_from proficiency level_from].freeze

    def value(field, reader)
      save_dc = class_save_dc(field, reader)
      modifier = save_dc && reader.modifier(save_dc["ability"])
      (8 + reader.proficiency(field["proficiency"]) + modifier).to_s if modifier
    end

    private

    def class_save_dc(field, reader)
      levels = 1..reader.typed_level(field["level_from"])
      levels.group_by { |level| reader.class_taken_at(field["class_from"], level) }.each_value do |class_levels|
        save_dc = reader.level_class_effects(field["class_from"], class_levels.first)["feature_save_dc"]
        return save_dc if save_dc && class_levels.size >= save_dc.fetch("level", 1)
      end
      nil
    end
  end
end
