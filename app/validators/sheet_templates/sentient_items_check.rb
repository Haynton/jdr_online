module SheetTemplates
  # What a sentient magic item has (character_fields.sentient_items, decision of 28 November, SRD 5.2.1): a label and a
  # help in the words of the game, the categories of items that never become sentient (a potion, a scroll), its
  # abilities (the keys of ability fields of the character sheet, rolled with dice: 4d6, the 3 highest kept) and its
  # traits, each a table rolled with one die (key, label, die, entries: up_to, label, help), the last entry reaching
  # the faces of the die
  class SentientItemsCheck < Check
    PARAMETERS = %w[label help excluded_categories abilities traits].freeze
    ABILITY_PARAMETERS = %w[keys dice sides keep_highest].freeze
    TRAIT_PARAMETERS = %w[key label die entries].freeze
    ENTRY_PARAMETERS = %w[up_to label help].freeze
    HELP_MAX_LENGTH = 300

    def call
      declaration = @sheet_template.character_fields.to_h["sentient_items"]
      return [] if declaration.nil?
      return [[:invalid_sentient_items, {}]] unless valid_declaration?(declaration)

      ability_errors(declaration["abilities"]) + declaration["traits"].flat_map { |trait| trait_errors(trait) } +
        duplicate_errors(declaration["traits"])
    end

    private

    def valid_declaration?(declaration)
      declaration.is_a?(Hash) && (declaration.keys - PARAMETERS).empty? && valid_label?(declaration["label"]) &&
        help?(declaration["help"]) && strings?(declaration["excluded_categories"]) &&
        declaration["abilities"].is_a?(Hash) && declaration["traits"].is_a?(Array) &&
        declaration["traits"].all?(Hash)
    end

    def ability_errors(abilities)
      return [[:invalid_sentient_abilities, {}]] unless valid_abilities?(abilities)

      ability_keys = character_fields.select { |field| field["type"] == "ability" }.pluck("key")
      (abilities["keys"] - ability_keys).map { |key| [:unknown_sentient_ability, { key: key.to_s }] }
    end

    def valid_abilities?(abilities)
      (abilities.keys - ABILITY_PARAMETERS).empty? && strings?(abilities["keys"]) && abilities["keys"].any? &&
        positive_integers?(abilities.values_at("dice", "sides", "keep_highest")) &&
        abilities["keep_highest"] <= abilities["dice"]
    end

    def trait_errors(trait)
      name = trait["label"].presence || trait["key"].to_s
      return [[:invalid_sentient_trait, { trait: name }]] unless valid_trait?(trait)
      return [] if valid_entries?(trait["entries"], trait["die"])

      [[:invalid_sentient_trait_entries, { trait: name }]]
    end

    def valid_trait?(trait)
      (trait.keys - TRAIT_PARAMETERS).empty? && valid_key?(trait["key"]) && valid_label?(trait["label"]) &&
        positive_integers?([trait["die"]]) && trait["entries"].is_a?(Array) && trait["entries"].any? &&
        trait["entries"].all?(Hash)
    end

    # Each entry reaches further on the die than the one before it, the last one its last face
    def valid_entries?(entries, die)
      reaches = entries.pluck("up_to")
      entries.all? { |entry| valid_entry?(entry) } && positive_integers?(reaches) && reaches == reaches.sort &&
        reaches.uniq.size == reaches.size && reaches.last == die
    end

    def valid_entry?(entry)
      (entry.keys - ENTRY_PARAMETERS).empty? && valid_label?(entry["label"]) && help?(entry["help"])
    end

    def help?(help)
      help.nil? || (help.is_a?(String) && help.present? && help.length <= HELP_MAX_LENGTH)
    end

    def strings?(values)
      values.is_a?(Array) && values.all?(String)
    end

    def positive_integers?(values)
      values.all? { |value| value.is_a?(Integer) && value.positive? }
    end

    def duplicate_errors(traits)
      keys = traits.pluck("key").compact
      keys.select { |key| keys.count(key) > 1 }.uniq.map { |key| [:duplicate_sentient_trait, { key: key }] }
    end
  end
end
