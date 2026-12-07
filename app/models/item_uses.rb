# How a player uses an item of their bag on their turn, from the window « Objets » of the card of the turn
# (character_fields.item_uses, decisions of Anthony, 4 December): the action of the turn it spends and whether one is
# used up, by the category of the item (« Potion »: the bonus action, one drunk), else the action of the turn of every
# item, kept; the action of the turn a weapon drawn or stowed spends (weapon_swap); the dice of the hit points it
# gives back, read in its field healing_from (a potion: 2d4+2). The game master applies the rest of the rule
class ItemUses
  def initialize(settings)
    @settings = settings.to_h
  end

  def offered? = @settings.present?

  def turn_action_of(item) = rule_of(item)["turn_action"] || @settings["turn_action"]

  def consumed?(item) = rule_of(item)["consumed"] == true

  def weapon_swap = @settings["weapon_swap"]

  # Its healing dice (CreatureDamage::Dice), nil without any it can roll
  def healing_of(item)
    key = @settings["healing_from"]
    CreatureDamage.parse(item.properties.to_h[key]) if key
  end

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
