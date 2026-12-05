module TurnItems
  # « Prendre en main » or « Ranger » a weapon on a turn (the equipment switch of the inventory, counted in the turn):
  # spends the action of the turn the template names (weapon_swap: the Interaction), gives or takes away its attack. A
  # cursed weapon in hand stays in it (Cursable)
  class WeaponSwap < Base
    private

    def allowed?(item) = item.weapon? && !(item.equipped? && item.bound_by_curse?)

    def turn_action_of(_item) = @item_uses.weapon_swap

    def act_on(item)
      drawn = !item.equipped?
      item.equip(drawn)
      record(drawn ? "weapon_drawn" : "weapon_stowed", item)
    end
  end
end
