require "test_helper"

# A page asks again for what it missed on a stream of its table (LiveStreamMessagesController): the messages that
# follow its last one, in order; « expired » when some are no longer kept; refused to anyone who may not hear the stream
class LiveStreamMessagesTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD)
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @game_table.participations.create!(user: @player, role: "player", status: "accepted")
    @first = LiveStreamMessage.last_position(GameTableChannel.stream_name_for(@game_table))
    3.times { |index| Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token-#{index}") }
  end

  test "the messages that follow the last one shown, in order" do
    sign_in @player
    ask_for_the_table_stream(after: @first + 1)

    assert_response :success
    assert_equal [@first + 2, @first + 3], response.parsed_body["messages"].pluck("position")
    assert_includes response.parsed_body["messages"].first["content"], 'target="token-1"'
    assert_equal @first + 3, response.parsed_body["last_position"]
  end

  test "nothing when the page has shown the last one" do
    sign_in @player
    ask_for_the_table_stream(after: @first + 3)

    assert_empty response.parsed_body["messages"]
  end

  test "expired when the messages that follow are no longer kept" do
    LiveStreamMessage.of_stream(GameTableChannel.stream_name_for(@game_table)).where(position: @first + 1).delete_all
    sign_in @player
    ask_for_the_table_stream(after: @first)

    assert response.parsed_body["expired"]
    assert_equal @first + 3, response.parsed_body["last_position"]
  end

  test "expired when a message between two kept ones is missing" do
    LiveStreamMessage.of_stream(GameTableChannel.stream_name_for(@game_table)).where(position: @first + 2).delete_all
    sign_in @player
    ask_for_the_table_stream(after: @first)

    assert response.parsed_body["expired"]
  end

  test "expired when the message that follows was emptied by the trimming of the journal" do
    LiveStreamMessage.of_stream(GameTableChannel.stream_name_for(@game_table)).where(position: @first + 1)
                     .update_all(content: "")
    sign_in @player
    ask_for_the_table_stream(after: @first)

    assert response.parsed_body["expired"]
  end

  test "a player never reads the stream of the game master" do
    sign_in @player
    get live_stream_messages_path, params: { signed_stream_name: signed_name(game_master_only: true), after: 0 }

    assert_response :forbidden
  end

  test "someone who is not at the table is refused" do
    sign_in User.create!(email: "stranger@example.com", username: "inconnu", password: TEST_PASSWORD)
    ask_for_the_table_stream(after: 0)

    assert_response :forbidden
  end

  test "a name signed for Turbo's own channel is refused" do
    sign_in @player
    get live_stream_messages_path,
        params: { signed_stream_name: Turbo::StreamsChannel.signed_stream_name(@game_table), after: 0 }

    assert_response :forbidden
  end

  private

  def ask_for_the_table_stream(after:)
    get live_stream_messages_path, params: { signed_stream_name: signed_name, after: }
  end

  def signed_name(game_master_only: false)
    GameTableChannel.signed_stream_name_for(@game_table, game_master_only:)
  end
end
