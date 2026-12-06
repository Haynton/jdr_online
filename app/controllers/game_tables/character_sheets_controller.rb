# The sheet of a character from the game room, read only, in the window of the room (game_rooms/_sheet_dialog);
# opened directly or without JavaScript, a page. Checked by the server: someone at the table (accepted), and then the
# game master sees any character of its players, a player only their own. Anything else is a 404. In the window, the
# game master gets the window of the character in tabs (decision of Anthony, 5 December: the same window as « Ma
# fiche » of the player): « En jeu » with what it manages (hit points, conditions, level, rests: its place in the strip
# of the fighters, CombatStrip), then the parts of its sheet; it reads every curse and persona of its inventory, and
# acts on them
module GameTables
  class CharacterSheetsController < ApplicationController
    include VariesOnTurboFrame

    def show
      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @game_table = participation.game_table
      @game_master = participation.game_master?
      @character = sheet_shown_to(participation)
      load_fighter_group(participation) if @game_master
    end

    private

    def sheet_shown_to(participation)
      return @game_table.characters.pc.find(params[:id]) if participation.game_master?

      own_character = participation.character
      raise ActiveRecord::RecordNotFound unless own_character&.id == params[:id].to_i

      own_character
    end

    def load_fighter_group(participation)
      @game_room = GameRoom.new(participation)
      @fighter_group = CombatStrip.new(@game_room).groups.find { |group| group.key == "character-#{@character.id}" }
    end
  end
end
