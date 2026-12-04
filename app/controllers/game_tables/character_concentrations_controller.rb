# The concentration of a player's character ended by hand (decision of Anthony, 4 December: a failed saving throw,
# the spell over), from its line on the card of the player or on the quick sheet of the game master: the game master
# for any player, a player for their own, a 404 for anyone else (SharesCharacterVitals). Written in the feed, and the
# line goes from the whole table at once (game_tables/character_vitals/_streams). Nothing held: a 422
module GameTables
  class CharacterConcentrationsController < ApplicationController
    include SharesCharacterVitals

    before_action { find_character_of_table(params[:character_vital_id]) }

    def destroy
      spell = @character.concentration_spell
      return head(:unprocessable_content) unless spell

      @character.concentration_spell = nil
      save_and_share do
        ChatMessage.record_event(@game_table, "concentration_ended", fighter: @character.name, spell: spell)
      end
    end
  end
end
