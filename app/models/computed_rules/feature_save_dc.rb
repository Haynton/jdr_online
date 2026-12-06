module ComputedRules
  # The save DC of the features of the class chosen in class_from (decision of Anthony, 6 December: « la DD des
  # capacités »): 8 + the proficiency + the modifier of the ability its effect feature_save_dc names
  # (ChoiceEffects::FeatureSaveDc), from the level it says. A plain number kept as a text, like the spell save DC
  # ("13"). Nothing for a class without one, below that level, or until the ability has a score
  class FeatureSaveDc < Base
    KEY = "feature_save_dc".freeze
    REQUIRED_PARAMETERS = %w[class_from proficiency level_from].freeze

    def value(field, reader)
      save_dc = reader.class_effects(field["class_from"])["feature_save_dc"]
      return unless save_dc && reader.typed_level(field["level_from"]) >= save_dc.fetch("level", 1)

      modifier = reader.modifier(save_dc["ability"])
      (8 + reader.proficiency(field["proficiency"]) + modifier).to_s if modifier
    end
  end
end
