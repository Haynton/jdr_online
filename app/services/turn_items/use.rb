module TurnItems
  # « Utiliser » an item of the bag on a turn (a potion, a rope, a scroll): every item but the weapons, armours and
  # shields, which « Attaquer » and the equipment are for. Spends the action of the turn its category says, takes one
  # away when its category is used up (a potion drunk), and writes « Grom utilise Potion de soins » in the feed; the
  # game master applies the rest (the hit points). The last one used up is gone from the bag: its line keeps a copy, for
  # the game master to put it back by undoing the line (decision of Anthony, 4 December)
  class Use < Base
    COPIED_ATTRIBUTES = %w[key name description properties attuned curse_revealed curse_lifted sentience].freeze

    private

    def allowed?(item) = !item.equippable?

    def turn_action_of(item) = @item_uses.turn_action_of(item)

    def act_on(item)
      return record("item_used", item) unless @item_uses.consumed?(item)

      last_one = item.attributes.slice(*COPIED_ATTRIBUTES) if item.quantity <= 1
      record("item_used", item, consumed: true, item_copy: last_one)
      item.take_one_away
    end
  end
end
