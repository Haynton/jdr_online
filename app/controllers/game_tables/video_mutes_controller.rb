# The game master cuts the microphone of someone of the table for everyone in the video call (decision of 1 December:
# the game master only, checked here, never by a hidden button). Only someone accepted at the table, never the game
# master themself; anyone else gets a 404. Only the person can turn their microphone back on (LiveKit lets nobody
# else do it). LiveKit out of reach or refusing: 502, the page says it
module GameTables
  class VideoMutesController < ApplicationController
    include TableOfGameMaster

    def create
      head :not_found and return unless VideoCalls::Server.configured?

      participation = muted_participation
      muted = VideoCalls::RoomAdmin.new(@game_table.video_room_token)
                                   .mute(VideoCalls::AccessToken.identity_of(participation), params.require(:track_sid))
      head(muted ? :no_content : :bad_gateway)
    end

    private

    def muted_participation
      participation_id = params.require(:identity).delete_prefix("participation-")
      @game_table.participations.accepted.player.find(participation_id)
    end
  end
end
