# A general action of a player on their turn, from the window « Actions »; a refused one shows the window again with
# why (422)
module GameTables
  module BoardTokens
    class GeneralActionsController < ApplicationController
      include TokenOfPlayer
      include SharesConditions
      include WaitsForAReaction

      before_action :wait_for_the_game_master_reaction, only: :create

      def new; end

      def create
        GeneralActions::Take.new(@token, params.require(:choice), params[:text]).call
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        TurnByTurns::MovementSender.new(@game_table).after_player_drop(@token)
        share_the_conditions(@token.character.reload)
        render formats: :turbo_stream
      rescue GeneralActions::Take::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end
    end
  end
end
