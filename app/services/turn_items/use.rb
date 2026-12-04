module TurnItems
  # « Utiliser » an item of the bag on a turn (a potion, a rope, a scroll): every item but the weapons, armours and
  # shields, which « Attaquer » and the equipment are for. Spends the action of the turn its category says, takes one
  # away when its category is used up (a potion drunk), and writes « Grom utilise Potion de soins » in the feed; the
  # game master applies the rest (the hit points)
  class Use < Base
    private

    def allowed?(item) = !item.equippable?

    def turn_action_of(item) = @item_uses.turn_action_of(item)

    def act_on(item)
      record("item_used", item)
      item.take_one_away if @item_uses.consumed?(item)
    end
  end
end
