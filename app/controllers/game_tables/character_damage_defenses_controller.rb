# The damage defenses of a player's character ticked by hand by the game master (decision of Anthony, 5 December:
# « une fenêtre pour cocher les résistances à la main, sur la fiche rapide »): its fields marked damage_defense
# (CharacterDamageDefenses#tick_damage_defenses), for what nothing else grants (a spell, a potion). The game master
# only, a 404 for anyone else. Sent to the whole table at once (game_tables/character_vitals/_streams); the window
# comes back to the game master alone, closed, with what is now ticked
module GameTables
  class CharacterDamageDefensesController < ApplicationController
    include SharesCharacterVitals

    before_action { find_character_of_table(params[:character_vital_id]) }
    before_action { raise ActiveRecord::RecordNotFound unless @participation.game_master? }

    def update
      permitted = @character.damage_defense_fields.to_h { |field| [field["key"], []] }
      @character.tick_damage_defenses(params.fetch(:damage_defenses, {}).permit(permitted).to_h)
      dialog = render_to_string(partial: "game_rooms/vitals/damage_defenses_dialog", formats: [:html],
                                locals: { character: @character })
      save_and_share(roller_streams: turbo_stream.replace("character-#{@character.id}-damage-defenses-dialog", dialog))
    end
  end
end
