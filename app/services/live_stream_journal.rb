# The live messages of a game table, numbered and kept a while, so that a page that missed some asks for them again
# (table_stream_source.js) instead of drawing the whole room again
module LiveStreamJournal
  KEPT_FOR = 1.hour

  # The number rides in a comment before the turbo streams: a page loaded before the journal still reads the message
  def self.numbered(position, content)
    "<!-- live-stream-position: #{position} -->#{content}"
  end
end
