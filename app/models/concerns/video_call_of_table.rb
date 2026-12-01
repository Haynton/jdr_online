# The room of a table in the video call (LiveKit): its name, a secret token, so that nobody guesses a room from its
# table; deleted with the table, the room closes and everyone in it is out at once (one request to LiveKit rather than
# one per person, Julien's review of 1 December; Participation leaves this case to it)
module VideoCallOfTable
  extend ActiveSupport::Concern

  included do
    has_secure_token :video_room_token
    after_destroy_commit :close_video_call
  end

  private

  def close_video_call
    VideoCalls::RoomAdmin.later(video_room_token, &:delete_room)
  end
end
