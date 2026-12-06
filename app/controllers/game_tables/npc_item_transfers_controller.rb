# The game master hands an item a creature carries to another creature still standing or to a player's character
# (decision of Anthony, 6 December: « depuis l'inventaire d'un PNJ ou d'un ennemi, donner un objet à un autre PNJ,
# ennemi et joueur aussi »), from the tab « Inventaire » of its window, as many as chosen
# (game_rooms/_item_handover_dialog). The game master of the table only, a creature of the table, an item it carries;
# anything else is a 404. The receiver, the feed (for the game master alone unless a player receives it), the room of
# the receiver: HandsItemsOver. Back to the list of the giver, redrawn in its window
module GameTables
  class NpcItemTransfersController < ApplicationController
    include TableOfGameMaster
    include SharesCharacterChanges
    include HandsItemsOver

    def create
      npc = @game_table.npcs.find(params[:npc_id])
      # Read by SharesCharacterChanges for the table, when a player's character receives it
      @participation = @game_table.participations.game_master.first
      hand_over(npc.inventory_items.find(params[:inventory_item_id]), :item_transferred)
      redirect_to game_table_npc_inventory_items_path(@game_table, npc), status: :see_other
    end

    private

    # Any character of the table: a player's, or a creature
    def item_receivers
      @game_table.characters
    end
  end
end
