# « Supprimer les vaincus », at the foot of the NPCs and enemies (game_tables/npcs/_defeated_group, asked first): every
# creature of the table at 0 hit points deleted at once (Character#defeated?, decision of Anthony, 5 December), with
# its tokens. The game master only. The page that asked is drawn again: the panel « Personnages » of the game room or
# « Préparer ma campagne »
module GameTables
  class DefeatedNpcsController < ApplicationController
    include TableOfGameMaster

    def destroy
      @game_table.transaction { @game_table.npcs.select(&:defeated?).each(&:destroy!) }

      respond_to do |format|
        format.turbo_stream { render turbo_stream: turbo_stream.refresh(request_id: nil) }
        format.html { redirect_to game_table_preparation_path(@game_table, tab: "npcs") }
      end
    end
  end
end
