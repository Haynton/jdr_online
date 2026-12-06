module GameTables
  # The content of a heavy panel of the game room, asked by its frame when the panel is opened
  class RoomPanelsController < ApplicationController
    include VariesOnTurboFrame

    plays_in_table_language

    def show
      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @game_room = GameRoom.new(participation)
      @panel = params[:id]
      raise ActiveRecord::RecordNotFound unless loaded_on_opening?(@panel)
    end

    private

    def loaded_on_opening?(panel)
      RoomPanelsHelper::LOADED_ON_OPENING.include?(panel) && @game_room.panels.include?(panel)
    end
  end
end
