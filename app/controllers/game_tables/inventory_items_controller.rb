# A player changes the inventory of their character, from the panel « Inventaire » of the game room: equips an armour, a
# shield or a weapon, or takes it off (update; decision of 26 November: a switch « Équipé », the armour and the shield
# one at a time, Equippable), or takes one of an item out (destroy; decision of 26 November: one at a time, an arrow
# shot or a potion drunk; the last one, asked first, removes the line), or the whole item (destroy with whole, its bin,
# asked first; decision of Anthony, 6 December: a player lowers or removes, never raises). Who may, the curse that holds
# the item, the answer: OwnInventoryItem. A magic item that requires it is attuned the same way (a switch « Lié »,
# Attunable)
module GameTables
  class InventoryItemsController < ApplicationController
    include OwnInventoryItem

    # Equips or takes off (equipped), or attunes or ends the attunement (attuned: a magic item that requires it, as
    # many at a time as the template says; past that, the panel says so)
    def update
      return attune if params.key?(:attuned)
      raise ActiveRecord::RecordNotFound unless @inventory_item.equippable?

      @inventory_item.equip(params[:equipped] == "1")
      redraw_inventory
    end

    def destroy
      params[:whole].present? ? @inventory_item.destroy : @inventory_item.take_one_away
      redraw_inventory
    end

    def attune
      raise ActiveRecord::RecordNotFound unless @inventory_item.requires_attunement?

      limit = @participation.game_table.attunement_limit
      error = @inventory_item.attune(params[:attuned] == "1", limit: limit)
      redraw_inventory(attunement_error: error && t(".too_many_attuned", count: limit))
    end

    private

    # Ending its attunement, taking it off or taking one out
    def giving_up_the_item?
      action_name == "destroy" || params[:attuned] == "0" || params[:equipped] == "0"
    end
  end
end
