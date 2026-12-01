require "test_helper"

# The token of the video call: signed with the secret of the LiveKit API, for the room of the table only, with the
# participation of the person as identity and their username as name, for a few minutes
class VideoCallAccessTokenTest < ActiveSupport::TestCase
  include LivekitEnvironment

  setup do
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    @participation = @game_table.participations.create!(user: create_user("joueur"), role: :player)
  end

  test "the token lets the person into the room of their table, signed with the secret of the API" do
    with_livekit_server do
      now = Time.zone.local(2026, 12, 1, 20, 0, 0)
      token = VideoCalls::AccessToken.new(@participation, now: now).call

      claims, header = JWT.decode(token, LivekitEnvironment::TEST_SERVER["LIVEKIT_API_SECRET"], true,
                                  algorithm: "HS256", verify_expiration: false, verify_not_before: false)

      assert_equal "HS256", header["alg"]
      assert_equal "APItestkey", claims["iss"]
      assert_equal "participation-#{@participation.id}", claims["sub"]
      assert_equal "joueur", claims["name"]
      assert_equal now.to_i, claims["nbf"]
      assert_equal (now + 10.minutes).to_i, claims["exp"]
      assert_equal({ "room" => @game_table.video_room_token, "roomJoin" => true, "canPublish" => true,
                     "canSubscribe" => true, "canUpdateOwnMetadata" => true }, claims["video"])
    end
  end

  test "a token signed with another secret is refused" do
    with_livekit_server do
      token = VideoCalls::AccessToken.new(@participation).call

      assert_raises(JWT::VerificationError) { JWT.decode(token, "another-secret", true, algorithm: "HS256") }
    end
  end

  test "each table has its own secret room" do
    other_table = GameTable.create!(name: "La Tour", status: GameTable::READY_STATUS)

    assert_equal 24, @game_table.video_room_token.length
    assert_not_equal @game_table.video_room_token, other_table.video_room_token
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
