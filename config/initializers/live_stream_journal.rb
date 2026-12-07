# Every broadcast of Turbo to a stream of a game table goes through the journal (LiveStreamJournal). Turbo is never
# reloaded, so this module is prepended once, here, and reads the reloaded code when it sends
module JournaledTableBroadcasts
  def broadcast_stream_to(*streamables, content:)
    game_table = streamables.flatten.first
    return super unless game_table.is_a?(GameTable)

    LiveStreamJournal::Writer.new(game_table, stream_name_from(streamables.flatten.compact_blank), content).call
  end
end

Rails.application.config.after_initialize do
  Turbo::StreamsChannel.singleton_class.prepend(JournaledTableBroadcasts)
end
