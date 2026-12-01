require "test_helper"

# The game master cuts the microphone of a player for the whole video call; the server checks the role and that the
# person is a player of the table, never only a hidden button. Someone removed from the table leaves the call
class VideoMutesTest < ActionDispatch::IntegrationTest
  include LivekitEnvironment

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @player_participation = @game_table.participations.create!(user: @player, role: :player)
  end

  test "the game master cuts the microphone of a player of the table" do
    with_livekit_server do
      with_livekit_requests do |requests|
        sign_in @game_master

        post game_table_video_mute_path(@game_table),
             params: { identity: "participation-#{@player_participation.id}", track_sid: "TR_mic" }

        assert_response :no_content
        assert_equal({ room: @game_table.video_room_token, identity: "participation-#{@player_participation.id}",
                       track_sid: "TR_mic", muted: true }, requests.pop.body)
      end
    end
  end

  test "LiveKit refusing, the game master is told by a 502" do
    with_livekit_server do
      with_livekit_requests(status: "500") do
        sign_in @game_master

        post game_table_video_mute_path(@game_table),
             params: { identity: "participation-#{@player_participation.id}", track_sid: "TR_mic" }

        assert_response :bad_gateway
      end
    end
  end

  test "a player cannot cut a microphone, and nobody outside the players of the table can be cut" do
    with_livekit_server do
      with_livekit_requests do |requests|
        other_table = GameTable.create!(name: "La Tour", status: GameTable::READY_STATUS)
        stranger = other_table.participations.create!(user: create_user("ailleurs"), role: :player)
        game_master_participation = @game_table.participations.find_by(user: @game_master)

        sign_in @player
        post game_table_video_mute_path(@game_table),
             params: { identity: "participation-#{game_master_participation.id}", track_sid: "TR_mic" }
        assert_response :not_found

        [stranger, game_master_participation].each do |participation|
          sign_in @game_master
          post game_table_video_mute_path(@game_table),
               params: { identity: "participation-#{participation.id}", track_sid: "TR_mic" }
          assert_response :not_found
        end
        assert requests.empty?
      end
    end
  end

  test "a player removed from the table is put out of its call" do
    with_livekit_server do
      with_livekit_requests do |requests|
        identity = "participation-#{@player_participation.id}"

        @player_participation.destroy!

        request = Timeout.timeout(5) { requests.pop }
        assert request.uri.path.end_with?("/RemoveParticipant")
        assert_equal({ room: @game_table.video_room_token, identity: identity }, request.body)
      end
    end
  end

  test "an invitation taken back asks nothing of LiveKit: it never let anyone into the call" do
    with_livekit_server do
      with_livekit_requests do |requests|
        invited = @game_table.participations.create!(user: create_user("invite"), role: :player, status: :pending)

        invited.destroy!

        assert requests.empty?
      end
    end
  end

  test "a table deleted closes its room in the call at once, with one request" do
    with_livekit_server do
      with_livekit_requests do |requests|
        room_name = @game_table.video_room_token

        @game_table.destroy!

        request = Timeout.timeout(5) { requests.pop }
        assert request.uri.path.end_with?("/DeleteRoom")
        assert_equal({ room: room_name }, request.body)
        sleep 0.2
        assert requests.empty?, "no request for each person of the table"
      end
    end
  end

  test "without a LiveKit server, nobody is muted and nothing is asked" do
    without_livekit_server do
      with_livekit_requests do |requests|
        sign_in @game_master

        post game_table_video_mute_path(@game_table),
             params: { identity: "participation-#{@player_participation.id}", track_sid: "TR_mic" }
        @player_participation.destroy!

        assert_response :not_found
        assert requests.empty?
      end
    end
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
