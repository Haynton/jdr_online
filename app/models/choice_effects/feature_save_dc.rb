module ChoiceEffects
  # The ability that sets the save DC of the features of a class, and the level it counts from (heroic fantasy: the
  # monk, Wisdom from level 2, its focus; the rogue, Dexterity from level 5, its cunning strike): { "ability" =>
  # "wisdom", "level" => 2 }. Read by the rule feature_save_dc (decision of Anthony, 6 December: « la DD des
  # capacités », beside the spell save DC). Its level is a whole number from 1 to 20, 1 when left out
  class FeatureSaveDc < Base
    KEY = "feature_save_dc".freeze
    TARGET_TYPE = "ability".freeze
    LEVELS = (1..20)

    def target_keys(value)
      [value.to_h["ability"].to_s]
    end

    def value_errors(value, **)
      level = value.to_h.fetch("level", 1)
      LEVELS.cover?(level) && level.is_a?(Integer) ? [] : [:invalid_feature_save_dc_level, {}]
    end

    def facts(value, fields_by_key)
      ability = fields_by_key.dig(value.to_h["ability"], "label")
      ability ? [[fact_label(:feature_save_dc), ability]] : []
    end
  end
end
