# What an NPC, an enemy or a companion carries (decision of Anthony, 5 December: each creature has its own sheet, so its
# own inventory; « un bouton inventaire pour l'ennemi dans sa carte en bas comme pour le joueur »): the items the game
# master gave it (GameTables::ItemGiftsController), in the window of the NPC over the game room (index; also the tab
# « Inventaire » of its window): one more or one fewer between − and + (update, delta; « quelque chose de plus clair »
# than a « −1 », decision of Anthony, 5 December), or the whole item taken away (destroy, asked first), the list
# redrawn in place. The game master of the table only (TableOfGameMaster), a creature of the table, an item it
# carries; anything else is a 404. No « Équipé » nor « Lié »: its attacks and its armour class come from its sheet,
# never from what it carries
module GameTables
  class NpcInventoryItemsController < ApplicationController
    include TableOfGameMaster
    include NpcDialogHelper
    include VariesOnTurboFrame

    before_action { @npc = @game_table.npcs.find(params[:npc_id]) }

    def index
    end

    def update
      @npc.inventory_items.find(params[:id]).change_quantity(params[:delta].to_i.clamp(-1, 1))
      redirect_to game_table_npc_inventory_items_path(@game_table, @npc), status: :see_other
    end

    def destroy
      @npc.inventory_items.find(params[:id]).destroy
      redirect_to game_table_npc_inventory_items_path(@game_table, @npc), status: :see_other
    end
  end
end
