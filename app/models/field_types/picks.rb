module FieldTypes
  # Several options of a list (the languages), count at most, stored as an array; granted: options always known,
  # shown and never stored (the Common tongue). With labels, a name for each option: the option is a key the rules read
  # (the damage type "fire") and the page shows its name (« feu »). damage_defense: the list says what a creature
  # withstands, the damage types it is immune, resistant or vulnerable to (DamageDefenses::KINDS), read by the server
  # when it takes its hit points
  class Picks < Base
    KEY = "picks".freeze
    OWN_PARAMETERS = %w[options labels count granted damage_defense].freeze
    REQUIRED_PARAMETERS = %w[options].freeze

    def partial
      "character_sheets/fields/picks"
    end

    def flow_group(_field)
      :picks
    end

    # The check boxes of the options picked; the hidden field before them sends "" so that none picked is a value too
    def convert(typed_value, _field)
      Array(typed_value).compact_blank.map(&:to_s)
    end

    def describes_character?(_field)
      true
    end

    # « Commun, Draconique et Elfique » on one line, rather than squeezed beside a level (decision of 26 November)
    def wide_in_summary?
      true
    end

    def error_for(value, field, **)
      return [:inclusion] unless value.is_a?(Array) && (value - field["options"].to_a).empty?

      [:too_many_picks, { count: field["count"] }] if field["count"] && value.size > field["count"]
    end

    # The options always known, then those picked: "Commun et Elfique"
    def summary_text(value, field)
      (field["granted"].to_a + Array(value).map { |option| option_label(option, field) }).to_sentence
    end

    # The options as [label, value], in their order: its check boxes (character_sheets/fields/_picks)
    def labelled_options(field)
      field["options"].to_a.map { |option| [option_label(option, field), option] }
    end

    def settings_errors(field, _fields)
      labels_errors(field) + damage_defense_errors(field)
    end

    private

    def option_label(option, field)
      index = field["options"].to_a.index(option)
      (index && field["labels"]&.at(index)) || option
    end

    def labels_errors(field)
      return [] unless field.key?("labels")
      return [] if field["labels"].to_a.size == field["options"].to_a.size

      [[:labels_not_matching_options, { count: field["options"].to_a.size }]]
    end

    def damage_defense_errors(field)
      return [] if !field.key?("damage_defense") || DamageDefenses::KINDS.include?(field["damage_defense"])

      [[:unknown_option, { setting: "damage_defense", option: field["damage_defense"].to_s }]]
    end
  end
end
