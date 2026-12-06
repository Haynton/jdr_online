# The notes of the game master on a player's character, from « Détails » of its window in the game room (decision of
# Anthony, 6 December): the game master of the table only (anyone else gets a 404), never read by the player, never
# written in the feed. Saved, the window opens again on its tab
module GameTables
  class CharacterNotesController < ApplicationController
    include TableOfGameMaster

    def update
      character = @game_table.characters.pc.find(params[:id])
      character.update_columns(gm_notes: params.dig(:character_notes, :gm_notes).presence)
      redirect_to game_table_character_sheet_path(@game_table, character, tab: "details"), status: :see_other
    end
  end
end
