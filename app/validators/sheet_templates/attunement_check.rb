module SheetTemplates
  # How many magic items a character may be attuned to at a time (character_fields.attunement: limit), when the template
  # says it (Attunable): a whole number from 1. And, if the template has cursed items, the value of an item that holds
  # its curse (curse_from, Cursable): a text field of the items
  class AttunementCheck < Check
    PARAMETERS = %w[limit curse_from].freeze

    def call
      attunement = @sheet_template.character_fields.to_h["attunement"]
      return [] if attunement.nil?
      return [[:invalid_attunement, {}]] unless valid_attunement?(attunement)
      return [] if attunement["curse_from"].nil? || curse_field?(attunement["curse_from"])

      [[:invalid_curse_field, { key: attunement["curse_from"].to_s }]]
    end

    private

    def valid_attunement?(attunement)
      attunement.is_a?(Hash) && (attunement.keys - PARAMETERS).empty? && attunement["limit"].is_a?(Integer) &&
        attunement["limit"].positive?
    end

    def curse_field?(key)
      fields_of("item_fields").any? { |field| field["key"] == key && field["type"] == "text" }
    end
  end
end
