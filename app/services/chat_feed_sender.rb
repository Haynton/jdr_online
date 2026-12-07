# The lines of the feed a page missed while its connection was down (RoomResync)
class ChatFeedSender
  # The lines after the last one the page shows, and the lines it shows that were undone since
  def self.current_streams(game_room, shown)
    last_shown_id = shown[:chat_after].to_i
    game_room.chat_feed.filter_map { |line| missed_stream(line, last_shown_id) }
  end

  def self.missed_stream(line, last_shown_id)
    rendering = { partial: "game_rooms/chat_line", locals: { line: } }
    return { action: :append, target: ChatMessage::FEED_TARGET, **rendering } if line.id > last_shown_id

    { action: :replace, target: line, method: :morph, **rendering } if line.undone?
  end
  private_class_method :missed_stream
end
