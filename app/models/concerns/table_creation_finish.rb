# The end of the creation of a table, and who hears of it at once
module TableCreationFinish
  extend ActiveSupport::Concern

  # The last step: the table is ready, players may join it.
  # The players waiting for the table (the waiting page listens to it, GameTableChannel) are sent on to their
  # character at once: the page refreshes and its controller sends them there. The invited players hear of it by
  # TableBroadcasts
  def finish_creation!
    update!(status: GameTable::READY_STATUS, creation_step: GameTable::CREATION_STEPS.size)
    Turbo::StreamsChannel.broadcast_refresh_to(self)
  end
end
