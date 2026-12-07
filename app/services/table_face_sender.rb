# What the pages open on a table show of its face, sent again when it changes, never by reloading them: its name in
# the game rooms, its name and its game master on the waiting page
class TableFaceSender
  def self.current_streams(game_room, _shown)
    [{ streams: "game_rooms/table_name_streams", locals: { game_table: game_room.game_table } }]
  end

  def initialize(game_table)
    @game_table = game_table
  end

  def show_the_name
    send_streams("game_rooms/table_name_streams")
    show_the_waiting_page
  end

  def show_the_waiting_page
    send_streams("game_tables/waiting_rooms/streams")
  end

  private

  def send_streams(partial)
    @game_table.in_its_language do
      streams = ApplicationController.render(partial:, formats: [:turbo_stream], locals: { game_table: @game_table })
      Turbo::StreamsChannel.broadcast_stream_to(@game_table, content: streams)
    end
  end
end
