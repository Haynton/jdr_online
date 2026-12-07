# The journal of the live streams of a game table: every message sent to one of them is numbered and kept for a while,
# so that a page that missed some (a lost connection, a message lost on the way) asks for them again
# (table_stream_source.js) instead of drawing the whole room again. Fed by every broadcast of Turbo to a table
# (config/initializers/live_stream_journal.rb)
module LiveStreamJournal
  KEPT_FOR = 1.hour
end
