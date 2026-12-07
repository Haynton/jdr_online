module LiveStreamJournal
  # Sent once every transaction around it is committed: a change rolled back is never sent. The lock of the stream
  # numbers the messages in the order they are kept, so that a catch-up never finds one missing that comes later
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
      message = keep
      ActionCable.server.broadcast(@stream_name, LiveStreamJournal.numbered(message.position, @content))
      trim_the_journal if (message.id % TRIMMED_EVERY).zero?
    rescue ActiveRecord::InvalidForeignKey
      nil # the table was deleted meanwhile: nobody listens to it any more
    end

    # Housekeeping, after the change is saved and sent: its failure never fails the action
    def trim_the_journal
      Trimmer.new.call
    rescue ActiveRecord::ActiveRecordError => error
      Rails.logger.error("LiveStreamJournal::Trimmer failed: #{error.class}: #{error.message}")
    end

    def keep
      LiveStreamMessage.transaction do
        lock_the_stream
        LiveStreamMessage.create!(game_table_id: @game_table.id, stream_name: @stream_name, content: @content,
                                  position: LiveStreamMessage.last_position(@stream_name) + 1)
      end
    end

    def lock_the_stream
      LiveStreamMessage.connection.execute(
        LiveStreamMessage.sanitize_sql_array(["SELECT pg_advisory_xact_lock(hashtextextended(?, 0))", @stream_name])
      )
    end
  end
end
