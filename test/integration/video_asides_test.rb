require "test_helper"

# An aside in the video call is announced by our server, never by the browser (which has no right to write its own
# attributes, nor its name, in LiveKit): only between two people accepted at the same table
class VideoAsidesTest < ActionDispatch::IntegrationTest
  include LivekitEnvironment

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    @game_master_participation = @game_table.participations.create!(user: @game_master, role: :game_master)
    @player_participation = @game_table.participations.create!(user: @player, role: :player)
  end

  test "someone of the table starts an aside with someone else of the table, then ends it" do
    with_livekit_server do
      with_livekit_requests do |requests|
        sign_in @player

        patch game_table_video_aside_path(@game_table), params: { with: identity(@game_master_participation) },
                                                        as: :json
        assert_response :no_content
        request = requests.pop
        assert request.uri.path.end_with?("/UpdateParticipant")
        assert_equal({ room: @game_table.video_room_token, identity: identity(@player_participation),
                       attributes: { aside_with: identity(@game_master_participation) } }, request.body)

        patch game_table_video_aside_path(@game_table), params: { with: "" }, as: :json
        assert_response :no_content
        assert_equal({ aside_with: "" }, requests.pop.body[:attributes])
      end
    end
  end

  test "no aside with someone of another table, nor for someone not accepted at the table" do
    with_livekit_server do
      with_livekit_requests do |requests|
        other_table = GameTable.create!(name: "La Tour", status: GameTable::READY_STATUS)
        stranger = other_table.participations.create!(user: create_user("ailleurs"), role: :player)
        invited = create_user("invite")
        @game_table.participations.create!(user: invited, role: :player, status: :pending)

        sign_in @player
        patch game_table_video_aside_path(@game_table), params: { with: identity(stranger) }, as: :json
        assert_response :not_found

        sign_in invited
        patch game_table_video_aside_path(@game_table), params: { with: identity(@player_participation) }, as: :json
        assert_response :not_found
        assert requests.empty?
      end
    end
  end

  test "LiveKit refusing, the page is told by a 502" do
    with_livekit_server do
      with_livekit_requests(status: "500") do
        sign_in @player

        patch game_table_video_aside_path(@game_table), params: { with: identity(@game_master_participation) },
                                                        as: :json

        assert_response :bad_gateway
      end
    end
  end

  private

  def identity(participation)
    VideoCalls::AccessToken.identity_of(participation)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
