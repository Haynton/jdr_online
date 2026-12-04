# A general action of a player on their turn (decisions of Anthony, 4 December), from the window « Actions » of the
# card of their turn: new loads into the window the general actions of the template and the improvised one; create
# takes one (GeneralActions::Take). Only the player of the token whose turn it is: anyone else is a 404 (like
# « Attaquer »). A refused one (out of its turn, its action used, an improvised one without words) shows the window
# again with why, a 422. A taken one goes in the feed and spends its action of the turn (to the card of the player and
# the quick sheet of the game master); « Foncer » adds to the moves of the turn, sent to both
module GameTables
  module BoardTokens
    class GeneralActionsController < ApplicationController
      include BoardMapOfTable
      include VariesOnTurboFrame

      layout false
      before_action :set_player_and_token

      def new; end

      def create
        GeneralActions::Take.new(@token, params.require(:choice), params[:text]).call
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        TurnByTurns::MovementSender.new(@game_table).to_game_master(@token)
        render formats: :turbo_stream
      rescue GeneralActions::Take::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      def set_player_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound if @participation.game_master?

        @game_table = @participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation)
      end
    end
  end
end
