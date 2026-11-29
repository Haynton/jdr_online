# How much a player's character carries in the game room, when the table counts the weight (decision of 29 November,
# SRD 5.2.1): the weight of its inventory, against what its Strength carries by its size
# (TemplateCopy#encumbrance_rule). Beyond it, its speed drops to the slowed speed of the template, shown wherever the
# room shows its speed (PlayerSheetPanelsHelper#own_stat_value); its sheet keeps its own speed
module CharacterEncumbrance
  extend ActiveSupport::Concern

  # The game master turned the weight on at the table (game_tables.encumbrance), and the template still says how
  def counts_encumbrance?
    pc? && complete? && game_table.encumbrance && game_table.asks_encumbrance?
  end

  # The weight of every item of the inventory, each times how many; an item without a weight weighs nothing
  def carried_weight
    weight_key = encumbrance_rule["weight_from"]
    inventory_items.sum { |item| item.properties.to_h[weight_key].to_f * item.quantity }
  end

  # The Strength score (with its bonuses) times the weight per point, by the size; nil until the score is placed
  def carrying_capacity
    score = computed_sheet_values[:scores][encumbrance_rule["strength_from"]]
    return if score.nil?

    score * encumbrance_rule["per_strength"] * size_factor
  end

  def encumbered?
    return false unless counts_encumbrance?

    capacity = carrying_capacity
    capacity.present? && carried_weight > capacity
  end

  # The slowed speed of the template when this field is the speed and the character carries too much, else nil
  def encumbered_value_of(field)
    encumbrance_rule["slowed_speed"] if field["key"] == encumbrance_rule["speed_from"] && encumbered?
  end

  # The field of the speed when the weight counts, to send it again when the inventory changes
  def encumbrance_speed_key
    encumbrance_rule["speed_from"] if counts_encumbrance?
  end

  private

  def encumbrance_rule
    game_table.encumbrance_rule.to_h
  end

  # A size the template does not name carries as a medium one
  def size_factor
    size = sheet.to_h[encumbrance_rule["size_from"]]
    encumbrance_rule.fetch("by_size", {}).fetch(size, 1)
  end
end
