# What is left of a turn besides the moves (TokenTurnActions, decision of 4 December): the player marks an action used
# on the card of their turn (played in the story), on its turn only; the game master marks it too, and alone gives one
# back. Only a person accepted at the table and a token they move (BoardToken#movable_by?): any other is a 404; an
# action the template does not declare, already used or out of its turn is a 422. The one who clicked gets the cells
# again in the answer, the other side in their room (TurnByTurns::TurnActionsSender)
module GameTables
  module BoardTokens
    class TurnActionsController < ApplicationController
      include BoardMapOfTable

      before_action :set_participation_and_token

      def create
        return head :unprocessable_content unless @token.spend_turn_action_as_a_player(params.require(:key))

        send_to_the_other_side
        render formats: :turbo_stream
      end

      def destroy
        raise ActiveRecord::RecordNotFound unless @participation.game_master?

        @token.give_back_turn_action(params[:key])
        send_to_the_other_side
        render :create, formats: :turbo_stream
      end

      private

      def send_to_the_other_side
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: @participation.game_master?)
      end

      def set_participation_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        @game_table = @participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation)
      end
    end
  end
end
