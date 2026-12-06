# The notes of the game master on a player's character, from « Détails » of its window in the game room (decision of
# Anthony, 6 December): the game master of the table only (anyone else gets a 404), never read by the player, never
# written in the feed. Saved, the form alone is drawn again (morphing: the window stays where it was scrolled)
module GameTables
  class CharacterNotesController < ApplicationController
    include TableOfGameMaster

    def update
      character = @game_table.characters.pc.find(params[:id])
      character.update_columns(gm_notes: params.dig(:character_notes, :gm_notes).presence)
      respond_to do |format|
        format.turbo_stream { render turbo_stream: notes_again(character) }
        format.html do
          redirect_to game_table_character_sheet_path(@game_table, character, tab: "details"), status: :see_other
        end
      end
    end

    private

    def notes_again(character)
      turbo_stream.replace("character-notes-form", method: :morph, partial: "game_tables/character_sheets/notes",
                                                   locals: { character: })
    end
  end
end
