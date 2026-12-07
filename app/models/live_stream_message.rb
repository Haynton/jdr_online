# One message sent to a live stream of a game table, numbered within its stream (LiveStreamJournal::Writer)
class LiveStreamMessage < ApplicationRecord
  belongs_to :game_table, optional: true # checked by its foreign key, without a query per message

  scope :of_stream, ->(stream_name) { where(stream_name:) }

  def self.last_position(stream_name)
    of_stream(stream_name).maximum(:position) || 0
  end
end
