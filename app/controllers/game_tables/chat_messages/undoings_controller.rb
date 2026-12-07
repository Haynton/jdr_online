# « Annuler » of the game master on a line of the feed of the game room (FeedUndos, decision of Anthony): only the game
# master of the table, on a line the registry knows and that keeps what to put back; anyone else, or another line, is
# a 404. A line already undone is a 422. Undone, the line is drawn again, struck through, for everyone who reads it,
# with the lines undone with it; what it put back goes to the pages that show it: the hit points of a target to the
# game master, what is left of the turn of the fighter to both sides, the values of a character to the whole table
# (SharesCharacterChanges, its slots and its card among them, and those whose healing was taken back) and its bag to
# its player (InventorySender)
module GameTables
  module ChatMessages
    class UndoingsController < ApplicationController
      include SharesCharacterChanges

      def create
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless @participation.game_master?

        @game_table = @participation.game_table
        @line = @game_table.chat_messages.find(params[:chat_message_id])
        raise ActiveRecord::RecordNotFound unless FeedUndos.offered?(@line) || @line.undone?

        send_the_changes(FeedUndos.of(@line).new(@line).call)
      rescue FeedUndos::Refused
        head :unprocessable_content
      end

      private

      def send_the_changes(result)
        ([@line] + result.lines).each(&:send_again_to_table)
        send_the_hit_points(result.target) if result.target
        send_the_turn(result.fighter) if result.fighter
        send_the_character(result.character) if result.character
        (result.healed - [result.character]).each { |healed| share_the_new_values(healed) }
        render turbo_stream: turbo_stream.replace(@line, method: :morph, partial: "game_rooms/chat_line",
                                                         locals: { line: @line })
      end

      def send_the_hit_points(target)
        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: target })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
      end

      def send_the_turn(fighter)
        TurnByTurns::TurnActionsSender.new(@game_table).after_undo(fighter)
        TurnByTurns::MovementSender.new(@game_table).after_undo(fighter)
      end

      def send_the_character(character)
        share_the_new_values(character)
        InventorySender.new(character).to_its_player
      end
    end
  end
end
