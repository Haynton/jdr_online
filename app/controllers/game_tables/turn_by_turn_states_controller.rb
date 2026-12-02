# What the turn by turn shows someone of the table, asked again by their page of the game room once its live
# connection comes back (stream_resync_controller.js): a message sent while it was down (a deploy, a network dropping,
# a computer waking up) is lost, and the strip would stay paused or a player would never get the window of their roll.
# Only someone accepted at the table; anyone else gets a 404
module GameTables
  class TurnByTurnStatesController < ApplicationController
    def show
      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      @game_room = GameRoom.new(participation)
      respond_to(&:turbo_stream)
    end
  end
end
