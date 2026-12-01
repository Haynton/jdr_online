require "test_helper"

# What our server asks of LiveKit for the room of a table: put someone out of the call, cut their microphone for
# everyone. Signed with the right to manage this one room; a refusal or LiveKit out of reach changes nothing else
class VideoCallRoomAdminTest < ActiveSupport::TestCase
  include LivekitEnvironment

  test "putting someone out of the call asks LiveKit, signed to manage this one room" do
    with_livekit_server do
      with_livekit_requests do |requests|
        assert VideoCalls::RoomAdmin.new("secret-room").remove("participation-12")

        request = requests.pop
        assert_equal "https://fumble-quest-test.livekit.cloud/twirp/livekit.RoomService/RemoveParticipant",
                     request.uri.to_s
        assert_equal({ room: "secret-room", identity: "participation-12" }, request.body)
        claims, = JWT.decode(request.token, LivekitEnvironment::TEST_SERVER["LIVEKIT_API_SECRET"], true,
                             algorithm: "HS256")
        assert_equal "APItestkey", claims["iss"]
        assert_equal({ "room" => "secret-room", "roomAdmin" => true }, claims["video"])
      end
    end
  end

  test "cutting a microphone names the track of the person" do
    with_livekit_server do
      with_livekit_requests do |requests|
        assert VideoCalls::RoomAdmin.new("secret-room").mute("participation-12", "TR_mic")

        request = requests.pop
        assert request.uri.path.end_with?("/MutePublishedTrack")
        assert_equal({ room: "secret-room", identity: "participation-12", track_sid: "TR_mic", muted: true },
                     request.body)
      end
    end
  end

  test "a refusal of LiveKit says no, and nothing is sent without a LiveKit server" do
    with_livekit_server do
      with_livekit_requests(status: "404") do
        assert_not VideoCalls::RoomAdmin.new("secret-room").remove("participation-12")
      end
    end
    without_livekit_server do
      with_livekit_requests do |requests|
        assert_not VideoCalls::RoomAdmin.new("secret-room").remove("participation-12")
        assert requests.empty?
      end
    end
  end

  test "LiveKit out of reach says no" do
    with_livekit_server do
      VideoCalls::RoomAdmin.sender = ->(*) { raise SocketError, "no such host" }

      assert_not VideoCalls::RoomAdmin.new("secret-room").remove("participation-12")
    ensure
      VideoCalls::RoomAdmin.sender = nil
    end
  end
end
