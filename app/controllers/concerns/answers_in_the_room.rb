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
end
