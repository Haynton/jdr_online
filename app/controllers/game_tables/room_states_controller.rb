module GameTables
  class RoomStatesController < ApplicationController
    def show
      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @game_room = GameRoom.new(participation)
      @streams = RoomResync.new(@game_room, params.permit(*RoomResync::SHOWN)).call
      respond_to(&:turbo_stream)
    end
  end
end
