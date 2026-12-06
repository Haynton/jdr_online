# A player gives an item of their character to another character (decision of Anthony, 6 December: « le joueur doit
# pouvoir donner à un autre joueur un objet de son inventaire »), within reach (HandOverReach: one cell around, seen),
# from the panel « Inventaire » of the game room, as many as they choose (game_rooms/_item_handover_dialog). Their own
# item only, and never one a curse holds (OwnInventoryItem); the receiver, the feed, the room of the receiver:
# HandsItemsOver. Out of reach since the window opened: the panel says so
module GameTables
  class OwnItemGiftsController < ApplicationController
    include OwnInventoryItem
    include HandsItemsOver

    def create
      unless HandOverReach.new(@participation.character).includes?(params[:character_id])
        return redraw_inventory(item_error: t(".out_of_reach"))
      end

      given = hand_over(@inventory_item, :item_handed_over)
      redraw_inventory(item_error: (t(".handed_over_meanwhile") unless given))
    end

    private

    def giving_up_the_item?
      true
    end

    def item_receivers
      @participation.game_table.characters
    end
  end
end
