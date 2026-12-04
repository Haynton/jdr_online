# « Annuler » of the game master on a line of the feed of the game room (FeedUndos, decision of Anthony): only the game
# master of the table, on a line the registry knows; anyone else, or another line, is a 404. A line already undone is
# a 422. Undone, the line is drawn again, struck through, for everyone who reads it; what it put back goes to the
# pages that show it: the hit points of the target to the game master, what is left of the turn of the attacker to
# both sides
module GameTables
  module ChatMessages
    class UndoingsController < ApplicationController
      def create
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        @line = @game_table.chat_messages.find(params[:chat_message_id])
        undo = FeedUndos.of(@line) or raise ActiveRecord::RecordNotFound
        send_the_changes(undo.new(@line).call)
      rescue FeedUndos::Refused
        head :unprocessable_content
      end

      private

      def send_the_changes(result)
        @line.send_again_to_table
        send_the_hit_points(result.target) if result.target
        TurnByTurns::TurnActionsSender.new(@game_table).after_undo(result.attacker) if result.attacker
        render turbo_stream: turbo_stream.replace(@line, partial: "game_rooms/chat_line", locals: { line: @line })
      end

      def send_the_hit_points(target)
        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: target })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
      end
    end
  end
end
