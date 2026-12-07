# A broadcast to a stream of a game table carries its number and its turbo streams (LiveStreamJournal::Writer): Turbo's
# test helpers (capture_turbo_stream_broadcasts...) read the turbo streams alone, as Turbo sends them elsewhere
module JournaledBroadcasts
  def broadcasts(stream_name)
    super.map do |payload|
      message = ActiveSupport::JSON.decode(payload)
      message.is_a?(Hash) && message.key?("position") ? ActiveSupport::JSON.encode(message["content"]) : payload
    end
  end
end

ActiveSupport.on_load(:active_support_test_case) { include JournaledBroadcasts }
