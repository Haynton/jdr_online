# The class a player's character that multiclasses keeps its unarmored defense from (CharacterUnarmoredDefense), picked
# in the panel « Ma fiche » of the game room by its player or the game master (SharesCharacterVitals: a 404 for anyone
# else); its new armour class goes to the whole table at once
module GameTables
  class UnarmoredDefensesController < ApplicationController
    include SharesCharacterVitals

    before_action { find_character_of_table(params[:character_vital_id]) }

    def update
      return head(:unprocessable_content) unless @character.choose_unarmored_defense(params[:option].to_s)

      save_and_share
    end
  end
end
