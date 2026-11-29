module SheetTemplates
  # How much a character carries (character_fields.encumbrance, decision of 29 November, SRD 5.2.1): its Strength
  # (strength_from: an ability of the sheet) times a weight (per_strength, in its unit: « kg », « lb »), by its size
  # (size_from: a list of the sheet; by_size: a number for some of its options, 1 for the others); the weight of each
  # item (weight_from: a number of the sheet of the items). Beyond it, the speed (speed_from: a number of the sheet)
  # drops to slowed_speed. The label and the short help of the setting of the table, in the words of the game
  class EncumbranceCheck < Check
    REQUIRED = %w[label help strength_from per_strength unit weight_from speed_from slowed_speed].freeze
    PARAMETERS = (REQUIRED + %w[size_from by_size]).freeze
    HELP_MAX_LENGTH = 300
    UNIT_MAX_LENGTH = 10

    def call
      declaration = @sheet_template.character_fields.to_h["encumbrance"]
      return [] if declaration.nil? || valid?(declaration)

      [[:invalid_encumbrance, {}]]
    end

    private

    def valid?(declaration)
      declaration.is_a?(Hash) && (REQUIRED - declaration.keys).empty? && (declaration.keys - PARAMETERS).empty? &&
        valid_texts?(declaration) && valid_numbers?(declaration) && valid_fields?(declaration) &&
        valid_sizes?(declaration)
    end

    def valid_texts?(declaration)
      valid_label?(declaration["label"]) && declaration["help"].is_a?(String) &&
        declaration["help"].length <= HELP_MAX_LENGTH && declaration["unit"].is_a?(String) &&
        declaration["unit"].strip.length.between?(1, UNIT_MAX_LENGTH)
    end

    def valid_numbers?(declaration)
      positive?(declaration["per_strength"]) && declaration["slowed_speed"].is_a?(Numeric) &&
        !declaration["slowed_speed"].negative?
    end

    def valid_fields?(declaration)
      field_of?(character_fields, declaration["strength_from"], "ability") &&
        field_of?(character_fields, declaration["speed_from"], "number") &&
        field_of?(fields_of("item_fields"), declaration["weight_from"], "number")
    end

    # Without a size list, no factor by size; with one, each factor names one of its options
    def valid_sizes?(declaration)
      return !declaration.key?("by_size") unless declaration.key?("size_from")

      size_field = character_fields.find { |field| field["key"] == declaration["size_from"] }
      return false unless size_field&.dig("type") == "choice"

      factors = declaration.fetch("by_size", {})
      factors.is_a?(Hash) && (factors.keys - size_field["options"].to_a).empty? &&
        factors.values.all? { |factor| positive?(factor) }
    end

    def field_of?(fields, key, type)
      fields.any? { |field| field["key"] == key && field["type"] == type }
    end

    def positive?(value)
      value.is_a?(Numeric) && value.positive?
    end
  end
end
