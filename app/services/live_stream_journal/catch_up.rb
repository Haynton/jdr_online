module LiveStreamJournal
  # The messages that follow the last one a page has shown, those a later one undoes left out (SupersededMessages).
  # Some no longer kept (or too many to send again): the page is told to draw the room again (expired)
  class CatchUp
    MOST_MESSAGES = 200

    def initialize(stream_name, after)
      @stream_name = stream_name
      @after = after
    end

    def call
      messages = LiveStreamMessage.of_stream(@stream_name).where(position: (@after + 1)..).order(:position)
                                  .limit(MOST_MESSAGES + 1).pluck(:position, :content)
      last_position = LiveStreamMessage.last_position(@stream_name)
      return { expired: true, last_position: } if expired?(messages, last_position)

      kept = SupersededMessages.new(messages).call
      { messages: kept.map { |position, content| { position:, content: } }, last_position: }
    end

    private

    def expired?(messages, last_position)
      return @after > last_position if messages.empty?

      messages.size > MOST_MESSAGES || messages.first.first != @after + 1 || gap_between?(messages) ||
        messages.any? { |_position, content| content.empty? }
    end

    def gap_between?(messages)
      messages.each_cons(2).any? { |(position, _), (next_position, _)| next_position != position + 1 }
    end
  end
end
