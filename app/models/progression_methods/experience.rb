module ProgressionMethods
  # By experience points: the game master gives them from the sheet of a character, kept with it (CharacterExperience,
  # characters.experience_points), named in the words of the game (points_label: « Points d'expérience »); once they
  # reach the next level of the thresholds of the template (level_thresholds), the game master is told, and still
  # gives the level (decision of 29 November)
  class Experience < Base
    KEY = "experience".freeze
    PARAMETERS = (COMMON_PARAMETERS + %w[points_label]).freeze
    REQUIRED_PARAMETERS = %w[points_label].freeze
    LABEL_MAX_LENGTH = SheetTemplates::Check::LABEL_MAX_LENGTH

    def parameters
      PARAMETERS
    end

    # Written here: Base#required_parameters reads the constant of Base, where it is written
    def required_parameters
      REQUIRED_PARAMETERS
    end

    def settings_errors(method, **)
      label = method["points_label"]
      return [] if label.nil? || (label.is_a?(String) && label.strip.present? && label.length <= LABEL_MAX_LENGTH)

      [[:invalid_points_label, { method: method["label"].presence || KEY, count: LABEL_MAX_LENGTH }]]
    end

    def counts_experience?
      true
    end
  end
end
