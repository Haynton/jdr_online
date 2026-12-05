# « Supprimer les vaincus », at the foot of the NPCs and enemies (game_tables/npcs/_defeated_group, asked first): every
# creature of the table at 0 hit points deleted at once (Character#defeated?, decision of Anthony, 5 December), with
# its tokens; or, from its own bin (npc_id, game_tables/npcs/_defeated_removal), one of them alone. The game master
# only. The page that asked is drawn again: the panel « Personnages » of the game room or « Préparer ma campagne »
module GameTables
  class DefeatedNpcsController < ApplicationController
    include TableOfGameMaster

    def destroy
      @game_table.transaction { defeated_npcs.each(&:destroy!) }

      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.refresh(request_id: nil) }
        format.html { redirect_to game_table_preparation_path(@game_table, tab: "npcs") }
      end
    end

    private

    # Only the defeated: a creature still standing is never deleted from here
    def defeated_npcs
      npcs = params[:npc_id] ? @game_table.npcs.where(id: params[:npc_id]) : @game_table.npcs
      npcs.select(&:defeated?)
    end
  end
end
