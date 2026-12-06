# The conditions of a player's character in the game room (decision of Anthony, 2 December: saved, like its hit
# points; FighterConditions): added from the window of the conditions, removed by a click on their chip. The game
# master for any player, a player for their own, a 404 for anyone else (SharesCharacterVitals); a key the template
# does not declare is refused. The new list goes to the whole table at once, with the other values of the character
# (game_tables/character_vitals/_streams)
module GameTables
  class CharacterConditionsController < ApplicationController
    include SharesCharacterVitals

    before_action { find_character_of_table(params[:character_vital_id]) }

    def create
      @character.add_condition(params[:key].to_s, source_id: params[:source_id])
      save_and_share
    end

    # One level up or down (exhaustion)
    def update
      @character.change_condition_level(params[:key].to_s, params[:step].to_i.clamp(-1, 1))
      save_and_share
    end

    def destroy
      @character.remove_condition(params[:key].to_s)
      save_and_share
    end
  end
end
