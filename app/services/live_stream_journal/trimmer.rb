module LiveStreamJournal
  # The messages older than KEPT_FOR, of every table: a stream that went quiet is trimmed too. The last message of each
  # stream stays, emptied: it carries the number the next one follows (CatchUp counts it as no longer kept)
  class Trimmer
    LATER_IN_ITS_STREAM = <<~SQL.squish.freeze
      EXISTS (SELECT 1 FROM live_stream_messages later
              WHERE later.stream_name = live_stream_messages.stream_name AND later.position > live_stream_messages.position)
    SQL

    def call
      old_messages = LiveStreamMessage.where(created_at: ...KEPT_FOR.ago)
      old_messages.where(LATER_IN_ITS_STREAM).delete_all
      old_messages.where.not(content: "").update_all(content: "")
    end
  end
end
