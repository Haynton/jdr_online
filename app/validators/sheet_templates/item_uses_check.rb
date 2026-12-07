module SheetTemplates
  # What using an item of the bag spends on a turn, from the window « Objets » (character_fields.item_uses,
  # decisions of 4 December, ItemUses): the action of the turn of every item (turn_action), and by category of item
  # (the « category » of its catalog entry, in the words of the game: « Potion ») another action of the turn and
  # whether one is used up (consumed); the action of the turn a weapon drawn or stowed spends (weapon_swap); and the
  # text field of the items whose dice give back hit points to who uses it (healing_from: a potion)
  class ItemUsesCheck < Check
    PARAMETERS = %w[turn_action categories weapon_swap healing_from].freeze
    CATEGORY_PARAMETERS = %w[category turn_action consumed].freeze
    MAX_CATEGORIES = 32

    def call
      item_uses = @sheet_template.character_fields.to_h["item_uses"]
      return [] if item_uses.nil?
      return [[:invalid_item_uses, {}]] unless item_uses.is_a?(Hash)

      settings_errors(item_uses) + categories_errors(item_uses["categories"])
    end

    private

    def settings_errors(item_uses)
      errors = (item_uses.keys - PARAMETERS).map { |parameter| [:unknown_item_use_parameter, { parameter: }] }
      errors << [:invalid_item_use_turn_action, {}] unless turn_action?(item_uses["turn_action"])
      swap = item_uses["weapon_swap"]
      errors << [:invalid_item_use_weapon_swap, {}] unless swap.nil? || turn_action?(swap)
      errors + healing_errors(item_uses["healing_from"])
    end

    def healing_errors(key)
      return [] if key.nil? || keys_of_type(fields_of("item_fields"), "text").include?(key)

      [[:invalid_item_use_healing_from, { type: type_name("text") }]]
    end

    def categories_errors(categories)
      return [] if categories.nil?
      return [[:invalid_item_use_categories, { count: MAX_CATEGORIES }]] unless valid_list?(categories)

      categories.flat_map { |rule| category_errors(rule) } + duplicate_errors(categories)
    end

    def valid_list?(categories)
      categories.is_a?(Array) && categories.all?(Hash) && categories.size.between?(1, MAX_CATEGORIES)
    end

    # The category is written as the catalog writes it: a label of the game
    def category_errors(rule)
      category = rule["category"].to_s
      errors = (rule.keys - CATEGORY_PARAMETERS).map do |parameter|
        [:unknown_item_use_category_parameter, { category:, parameter: }]
      end
      errors << [:invalid_item_use_category, { count: LABEL_MAX_LENGTH }] unless valid_label?(rule["category"])
      errors << [:invalid_item_use_category_rule, { category: }] unless valid_rule?(rule)
      errors
    end

    def valid_rule?(rule)
      turn_action = rule["turn_action"]
      (turn_action.nil? || turn_action?(turn_action)) && [nil, true, false].include?(rule["consumed"])
    end

    def duplicate_errors(categories)
      names = categories.pluck("category").compact
      duplicates = names.select { |name| names.count(name) > 1 }.uniq
      duplicates.map { |name| [:duplicate_item_use_category, { category: name }] }
    end
  end
end
