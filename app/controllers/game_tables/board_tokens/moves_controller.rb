# A token dragged to another cell of the board (decision of 27 November): the game master moves any token, anywhere
# but on another token; a player only the token of their own character and those of its companions, and only where a
# way leads, stopping before a token they cannot see (TokenMovement#walk_as_a_player). During the turns, a player moves
# a token only on its turn, within what is left of its moves (decision of 3 December). Only a person accepted at the
# table; a token they may not move is a 404, a cell refused or a move out of its turn a 422. The one who moved gets
# the tokens drawn again at once (a player's may have stopped short of the cell dropped on); the players see the new
# place (BoardTokensSender), and so does the game master when a player moved: the page of the game master follows only
# its own clicks otherwise.
# A player's token that walks on an event of the map (a trap) tells the game master alone (MapEvents::Trigger)
module GameTables
  module BoardTokens
    class MovesController < ApplicationController
      include BoardMapOfTable

      before_action :set_participation_and_token

      def update
        column, row = params.require(%i[column row]).map { |value| Integer(value, exception: false) }
        return head :unprocessable_content unless column && row && its_turn_to_move?

        walk = move_to(column, row)
        return head :unprocessable_content unless walk

        MapEvents::Trigger.new(@token, walk).call unless @participation.game_master?
        send_the_new_place
        render(@participation.game_master? ? "game_tables/board_tokens/show" : "update", formats: :turbo_stream)
      end

      private

      def set_participation_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        @game_table = @participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation) && map_seen?
      end

      # A map still hidden from the players (drawn in the map editor of the room, until « Terminer »): none for them
      def map_seen?
        @game_table.board_map_seen_by(game_master: @participation.game_master?).present?
      end

      def its_turn_to_move?
        @participation.game_master? || !@token.turns_running? || @token.its_turn?
      end

      # The cells the token goes over, nil when it may not stop there: straight there for the game master, the way of
      # a player otherwise
      def move_to(column, row)
        return @token.walk_as_a_player(column, row) unless @participation.game_master?

        walk = [[@token.column, @token.row], [column, row]]
        @token.assign_attributes(column:, row:)
        walk if @token.save_on_its_cell
      end

      def send_the_new_place
        sender = BoardTokensSender.new(@game_table)
        sender.call([@token.character])
        return if @participation.game_master?

        sender.send_game_master_tokens
        send_what_is_left_to_the_game_master if @token.moves_counted_on_its_turn?
      end

      # On the quick sheet of the turn, on his page alone: what is left to another is no business of the players
      def send_what_is_left_to_the_game_master
        @game_table.in_its_language do
          Turbo::StreamsChannel.broadcast_replace_to(
            @game_table, GameTableChannel::GAME_MASTER_AUDIENCE,
            target: "turn-movement-#{@token.id}", partial: "game_rooms/turn_panel/movement", locals: { token: @token }
          )
        end
      end
    end
  end
end
