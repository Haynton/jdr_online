require "test_helper"

# The token of the video call, asked by the game room: only for someone accepted at the table, and only when the site
# has a LiveKit server. The secret of the API never reaches the page
class VideoTokensTest < ActionDispatch::IntegrationTest
  include LivekitEnvironment

  setup do
    @player = create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    @participation = @game_table.participations.create!(user: @player, role: :player)
  end

  test "someone accepted at the table gets the address of the server and a token for its room" do
    with_livekit_server do
      sign_in @player

      post game_table_video_token_path(@game_table)

      assert_response :ok
      answer = response.parsed_body
      assert_equal "wss://fumble-quest-test.livekit.cloud", answer["url"]
      assert_equal "participation-#{@participation.id}", answer["identity"]
      claims, = JWT.decode(answer["token"], LivekitEnvironment::TEST_SERVER["LIVEKIT_API_SECRET"], true,
                           algorithm: "HS256")
      assert_equal @game_table.video_room_token, claims.dig("video", "room")
      assert_not_includes response.body, LivekitEnvironment::TEST_SERVER["LIVEKIT_API_SECRET"]
    end
  end

  test "someone not accepted at the table gets no token" do
    with_livekit_server do
      invited = create_user("invite")
      @game_table.participations.create!(user: invited, role: :player, status: :pending)

      [create_user("inconnu"), invited].each do |user|
        sign_in user
        post game_table_video_token_path(@game_table)
        assert_response :not_found
      end
    end
  end

  test "without a LiveKit server, no token" do
    without_livekit_server do
      sign_in @player

      post game_table_video_token_path(@game_table)

      assert_response :not_found
    end
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
