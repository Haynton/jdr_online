# System tests of the journal of the live streams (LiveStreamJournal, table_stream_source.js): the messages that reach
# the streams of a page are lost, as with a connection down, then the page connects again
module LostLiveMessages
  def drop_what_the_streams_receive
    execute_script(<<~JS)
      document.querySelectorAll("table-stream-source").forEach((stream) => {
        stream.dispatchMessageEvent = ({ position }) => { stream.droppedUpTo = position }
      })
    JS
  end

  # Every message kept for the streams of the page has reached it, and been lost
  def wait_until_dropped
    deadline = Time.current + Capybara.default_max_wait_time
    sleep 0.05 until all_dropped? || Time.current > deadline
    assert all_dropped?, "every message sent to the page reaches it"
  end

  def connect_the_streams_again
    execute_script(<<~JS)
      document.querySelectorAll("table-stream-source").forEach((stream) => {
        delete stream.dispatchMessageEvent
        stream.subscriptionConnected()
      })
    JS
  end

  def stop_dropping
    execute_script(<<~JS)
      document.querySelectorAll("table-stream-source").forEach((stream) => delete stream.dispatchMessageEvent)
    JS
  end

  private

  def all_dropped?
    streams = evaluate_script(<<~JS)
      [...document.querySelectorAll("table-stream-source")]
        .map((stream) => [stream.getAttribute("signed-stream-name"), stream.droppedUpTo ?? stream.lastPosition])
    JS
    streams.all? do |signed_stream_name, shown|
      stream_name = Turbo.signed_stream_verifier.verified(signed_stream_name,
                                                          purpose: GameTableChannel::SIGNATURE_PURPOSE)
      shown == LiveStreamMessage.last_position(stream_name)
    end
  end
end
