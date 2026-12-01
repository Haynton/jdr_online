# The token of the video call, asked by the game room each time it joins the call (video_call_controller.js). Only
# someone accepted at the table gets one (the same rule as GameTableChannel: an invitation still pending is not
# enough); anyone else, or a site without a LiveKit server, gets a 404. The secret of the LiveKit API never leaves the
# server: the page only receives the address of the server and a token for its own room, signed here
module GameTables
  class VideoTokensController < ApplicationController
    def create
      head :not_found and return unless VideoCalls::Server.configured?

      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      render json: {
        url: VideoCalls::Server.url,
        token: VideoCalls::AccessToken.new(participation).call,
        identity: VideoCalls::AccessToken.identity_of(participation)
      }
    end
  end
end
