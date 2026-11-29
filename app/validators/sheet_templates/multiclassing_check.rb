module SheetTemplates
  # How a character takes levels in other classes (character_fields.multiclassing, decision of 28 November, SRD 5.2.1):
  # the class list (class_from: a list whose options have effects), the label and the short help of the setting of the
  # table, in the words of the game. Each class says what it asks and gives in its effect multiclass, checked with the
  # other effects (ChoiceEffects::Multiclass)
  class MulticlassingCheck < Check
    PARAMETERS = %w[class_from label help].freeze
    HELP_MAX_LENGTH = 300

    def call
      declaration = @sheet_template.character_fields.to_h["multiclassing"]
      return [] if declaration.nil?
      return [] if valid?(declaration)

      [[:invalid_multiclassing, {}]]
    end

    private

    def valid?(declaration)
      declaration.is_a?(Hash) && (declaration.keys - PARAMETERS).empty? && class_list?(declaration["class_from"]) &&
        valid_label?(declaration["label"]) && declaration["help"].is_a?(String) &&
        declaration["help"].length <= HELP_MAX_LENGTH
    end

    def class_list?(key)
      character_fields.any? { |field| field["key"] == key && field["type"] == "choice" && field["effects"].is_a?(Hash) }
    end
  end
end
