# The game master gives the next level to a player's character, from its window in the game room (decision of
# 26 November): one level at a time, never beyond the last (Character#grant_level). The player then makes the choices
# of that level (GameTables::LevelUpsController). Written in the chat; the player sees the level waiting at the top of
# « Ma fiche », the game master the button of the window replaced (LevelGrantSender: the room never reloads). Only the
# game master of the table, for a complete character of a player (a 404 otherwise)
module GameTables
  class LevelGrantsController < ApplicationController
    include TableOfGameMaster

    def create
      character = @game_table.characters.pc.complete.find(params[:character_id])
      return head(:unprocessable_content) unless character.grant_level

      character.save!
      ChatMessage.record_event(@game_table, :level_granted, character: character.name, level: character.level_up_to)
      LevelGrantSender.new(character).to_its_player
      answer(character)
    end

    private

    def answer(character)
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.update(helpers.level_grant_id(character),
                                                   method: :morph, partial: "game_rooms/level_grant",
                                                   locals: { character:, game_table: @game_table })
        end
        format.html { redirect_to game_table_character_sheet_path(@game_table, character), status: :see_other }
      end
    end
  end
end
