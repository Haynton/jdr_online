require "test_helper"

# Every broadcast of Turbo to a stream of a game table is numbered within its stream, kept, then sent with its number
# once committed (LiveStreamJournal::Writer, through config/initializers/live_stream_journal.rb)
class LiveStreamJournalWriterTest < ActiveSupport::TestCase
  include ActionCable::TestHelper

  setup do
    game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: game_master, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @table_stream = GameTableChannel.stream_name_for(@game_table)
    @game_master_stream = GameTableChannel.stream_name_for(@game_table, game_master_only: true)
  end

  test "each stream numbers its own messages, sent with their number" do
    game_master_last = LiveStreamMessage.last_position(@game_master_stream)
    2.times { Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token") }
    GameTableChannel.broadcast_remove_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, target: "secret")

    assert_equal [1, 2], LiveStreamMessage.of_stream(@table_stream).order(:position).pluck(:position)
    assert_equal game_master_last + 1, LiveStreamMessage.last_position(@game_master_stream)
    sent = ActionCable.server.pubsub.broadcasts(@table_stream).map { |payload| JSON.parse(payload) }
    assert_equal [1, 2], sent.map { |message| message[/live-stream-position: (\d+)/, 1].to_i }
    assert_match(/\A<!-- live-stream-position: 1 --><turbo-stream action="remove" target="token">/, sent.first)
  end

  test "a message of a change rolled back is neither kept nor sent" do
    ActiveRecord::Base.transaction(requires_new: true) do
      Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token")
      raise ActiveRecord::Rollback
    end

    assert_empty LiveStreamMessage.of_stream(@table_stream)
    assert_empty broadcasts(@table_stream)
  end

  test "a message of a change is sent once it is committed" do
    ActiveRecord::Base.transaction(requires_new: true) do
      Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token")
      assert_empty broadcasts(@table_stream), "nothing leaves before the change is committed"
    end

    assert_equal 1, broadcasts(@table_stream).size
  end

  test "the old messages of every stream are trimmed, the last of each emptied" do
    stale_messages(3)
    other_stream = "#{@table_stream}:other"
    LiveStreamMessage.create!(game_table: @game_table, stream_name: other_stream, position: 7, content: "old",
                              created_at: (LiveStreamJournal::KEPT_FOR + 1.minute).ago)

    LiveStreamJournal::Trimmer.new.call

    assert_equal [[3, ""]], LiveStreamMessage.of_stream(@table_stream).pluck(:position, :content)
    assert_equal [[7, ""]], LiveStreamMessage.of_stream(other_stream).pluck(:position, :content)
  end

  test "the recent messages are kept" do
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token")
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token")

    LiveStreamJournal::Trimmer.new.call

    assert_equal 2, LiveStreamMessage.of_stream(@table_stream).where.not(content: "").count
  end

  test "a message to a table deleted meanwhile is neither kept nor sent" do
    deleted_table = GameTable.new(id: GameTable.maximum(:id) + 1)

    assert_nothing_raised { Turbo::StreamsChannel.broadcast_remove_to(deleted_table, target: "token") }
    assert_empty broadcasts(GameTableChannel.stream_name_for(deleted_table))
  end

  test "a stream of another object is sent as Turbo sends it, without a number" do
    user = User.create!(email: "other@example.com", username: "autre", password: TEST_PASSWORD)
    assert_no_difference -> { LiveStreamMessage.count } do
      Turbo::StreamsChannel.broadcast_remove_to(user, target: "bell")
    end

    payload = ActionCable.server.pubsub.broadcasts(user.to_gid_param).first
    assert_kind_of String, JSON.parse(payload)
  end

  test "the messages of a table leave with it" do
    Turbo::StreamsChannel.broadcast_remove_to(@game_table, target: "token")
    @game_table.destroy

    assert_empty LiveStreamMessage.where(game_table_id: @game_table.id)
  end

  test "nothing broadcasts to Action Cable around the journal" do
    sources = Rails.root.glob("{app,lib,config}/**/*.rb").select do |path|
      path.read(encoding: "UTF-8").include?("ActionCable.server.broadcast")
    end

    assert_equal [Rails.root.join("app/services/live_stream_journal/writer.rb")], sources,
                 "a message sent straight to a stream of a table would have no number: send it with Turbo's broadcasts"
  end

  private

  def stale_messages(count)
    (1..count).each do |position|
      LiveStreamMessage.create!(game_table: @game_table, stream_name: @table_stream, position:, content: "old",
                                created_at: (LiveStreamJournal::KEPT_FOR + 1.minute).ago)
    end
  end
end
