# How a player uses an item of their bag on their turn, from the window « Inventaire » of the card of the turn
# (character_fields.item_uses, decisions of Anthony, 4 December): the action of the turn it spends and whether one is
# used up, by the category of the item (« Potion »: the bonus action, one drunk), else the action of the turn of every
# item, kept; and the action of the turn a weapon drawn or stowed spends (weapon_swap). The game master applies the
# rest of the rule (the hit points of a potion)
class ItemUses
  def initialize(settings)
    @settings = settings.to_h
  end

  def offered? = @settings.present?

  def turn_action_of(item) = rule_of(item)["turn_action"] || @settings["turn_action"]

  def consumed?(item) = rule_of(item)["consumed"] == true

  def weapon_swap = @settings["weapon_swap"]

  # Every action of the turn the window may spend: once all are used, its button greys
  def turn_actions
    ([@settings["turn_action"], weapon_swap] + categories.pluck("turn_action")).compact.uniq
  end

  private

  def categories = @settings["categories"].to_a

  def rule_of(item)
    categories.find { |rule| rule["category"] == item.properties.to_h["category"] } || {}
  end
end
