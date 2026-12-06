# A player gives an item of their character to the character of another player (decision of Anthony, 6 December: « le
# joueur doit pouvoir donner à un autre joueur un objet de son inventaire »), from the panel « Inventaire » of the game
# room, as many as they choose (game_rooms/panels/_item_handover_dialog). Their own item only, and never one a curse
# holds (OwnInventoryItem); the receiver, the feed, the room of the receiver: HandsItemsOver
module GameTables
  class OwnItemGiftsController < ApplicationController
    include OwnInventoryItem
    include HandsItemsOver

    def create
      hand_over(@inventory_item, :item_handed_over)
      redraw_inventory
    end

    private

    def giving_up_the_item?
      true
    end

    # The characters of the other players only
    def item_receivers
      @participation.game_table.characters.pc
    end
  end
end
