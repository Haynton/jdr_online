# Someone of the table starts or ends an aside in the video call: our server checks that both are accepted at the
# table, then tells LiveKit, which shows the aside to every page of the call (VideoCalls::RoomAdmin#announce_aside).
# The voice itself is kept from the others by the browser (its permissions, imposed by the LiveKit server). Someone
# not accepted at the table, or an aside with someone of another table, gets a 404; LiveKit refusing, a 502
module GameTables
  class VideoAsidesController < ApplicationController
    def update
      head :not_found and return unless VideoCalls::Server.configured?

      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      announced = VideoCalls::RoomAdmin.new(participation.game_table.video_room_token)
                                       .announce_aside(VideoCalls::AccessToken.identity_of(participation),
                                                       aside_identity(participation.game_table))
      head(announced ? :no_content : :bad_gateway)
    end

    private

    # The other person of the aside, someone accepted at the same table; nothing when the aside ends
    def aside_identity(game_table)
      identity = params[:with].to_s
      return "" if identity.blank?

      other = game_table.participations.accepted.find(identity.delete_prefix("participation-"))
      VideoCalls::AccessToken.identity_of(other)
    end
  end
end
