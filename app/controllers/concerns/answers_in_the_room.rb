# An action of the game room answered in place, its message in a bubble: never by loading the room again, which
# closed every window open in it. Without JavaScript, back to the room with the message
module AnswersInTheRoom
  extend ActiveSupport::Concern

  private

  def answer_in_the_room(**message)
    respond_to do |format|
      format.turbo_stream do
        message.each { |kind, text| flash.now[kind] = text }
        render "shared/flash_stream", status: message.key?(:alert) ? :unprocessable_content : :ok
      end
      format.html { redirect_to game_table_path(@game_table), **message }
    end
  end

  # The windows of « Préparer ma campagne » (an NPC, an item, a map) open in the game room too, the only page among
  # theirs that sends the header of table_language.js: saved there, only what changed is drawn again behind them
  def opened_from_the_game_room?
    asked_from_a_page_in_table_language?
  end

  # A panel loaded on opening (RoomPanelsHelper) loaded again, the rest of the room left as it is
  def reload_the_room_panel(panel)
    render turbo_stream: render_to_string(partial: "game_rooms/panel_reloaded", formats: :turbo_stream,
                                          locals: { game_table: @game_table, panel: })
  end
end
