# A quick sheet of the strip of the fighters, loaded in its frame when the game master opens it (game_rooms/
# _combat_sheet): the strip no longer holds the whole sheet of every fighter. Its id is the key of the place
# (CombatStrip.place_key). The game master only; anyone else, or a place gone from the strip, gets a 404
module GameTables
  class CombatSheetsController < ApplicationController
    include TableOfGameMaster

    def show
      @game_room = GameRoom.new(@game_table.participations.find_by!(user: current_user))
      @group = CombatStrip.new(@game_room).groups.find { |group| group.key == params[:id] }
      return head :not_found unless @group

      @on_card = params[:on_card].present?
      render layout: false
    end
  end
end
