require "test_helper"

# The catch-up sends a piece replaced again further on once, in its last state (LiveStreamJournal::SupersededMessages)
class LiveStreamJournalSupersededMessagesTest < ActiveSupport::TestCase
  test "a piece replaced again further on is sent once, in its last state" do
    messages = [[1, stream("replace", "strip", "one")], [2, stream("append", "chat", "line")],
                [3, stream("replace", "strip", "two")]]

    assert_equal [2, 3], kept_positions(messages)
  end

  test "an update is undone by a later update or replace, a replace only by a later replace" do
    messages = [[1, stream("update", "card", "one")], [2, stream("update", "card", "two")],
                [3, stream("replace", "board", "one")], [4, stream("update", "board", "two")]]

    assert_equal [2, 3, 4], kept_positions(messages)
  end

  test "a removal, an append and a message of several streams are always kept" do
    two_streams = stream("replace", "strip", "one") + stream("replace", "chat", "one")
    messages = [[1, stream("remove", "strip", "")], [2, two_streams], [3, stream("append", "chat", "line")],
                [4, stream("append", "chat", "line")], [5, stream("replace", "strip", "two")]]

    assert_equal [1, 2, 3, 4, 5], kept_positions(messages)
  end

  test "a replace by morphing counts as a replace" do
    morphed = %(<turbo-stream action="replace" target="strip" method="morph"><template>one</template></turbo-stream>)

    assert_equal [2], kept_positions([[1, morphed], [2, stream("replace", "strip", "two")]])
  end

  private

  def stream(action, target, html)
    %(<turbo-stream action="#{action}" target="#{target}"><template>#{html}</template></turbo-stream>)
  end

  def kept_positions(messages)
    LiveStreamJournal::SupersededMessages.new(messages).call.map(&:first)
  end
end
