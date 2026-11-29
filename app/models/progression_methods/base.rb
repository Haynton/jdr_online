module ProgressionMethods
  # What every way says of itself: its key, the settings a template gives it, and whether the characters count
  # experience points
  class Base
    COMMON_PARAMETERS = %w[type label help].freeze
    REQUIRED_PARAMETERS = [].freeze

    def key
      self.class::KEY
    end

    def parameters
      COMMON_PARAMETERS
    end

    def required_parameters
      REQUIRED_PARAMETERS
    end

    def settings_errors(_method, **)
      []
    end

    def counts_experience?
      false
    end
  end
end
