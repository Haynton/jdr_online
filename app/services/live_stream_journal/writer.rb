module LiveStreamJournal
  # Numbers a message of a stream of a game table, keeps it, then sends it with its number. Once every transaction
  # around it is committed: a change rolled back is never sent. The lock of the stream numbers the messages in the order
  # they are kept, so that a page asking for what follows a number never finds one missing that comes later
  class Writer
    TRIMMED_EVERY = 100

    def initialize(game_table, stream_name, content)
      @game_table = game_table
      @stream_name = stream_name
      @content = content
    end

    def call
      ActiveRecord.after_all_transactions_commit { keep_and_send }
    end

    private

    def keep_and_send
      message = LiveStreamMessage.transaction do
        lock_the_stream
        LiveStreamMessage.create!(game_table: @game_table, stream_name: @stream_name, content: @content,
                                  position: LiveStreamMessage.last_position(@stream_name) + 1)
      end
      ActionCable.server.broadcast(@stream_name, { position: message.position, content: @content })
      trim_the_stream(message.position) if (message.position % TRIMMED_EVERY).zero?
    end

    def lock_the_stream
      LiveStreamMessage.connection.execute(
        LiveStreamMessage.sanitize_sql_array(["SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", @stream_name])
      )
    end

    # The last message stays: it carries the number the next one follows
    def trim_the_stream(last_position)
      LiveStreamMessage.of_stream(@stream_name).where(position: ...last_position)
                       .where(created_at: ...KEPT_FOR.ago).delete_all
    end
  end
end
