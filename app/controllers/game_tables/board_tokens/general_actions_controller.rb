# A general action of a player on their turn, from the window « Actions »; a refused one shows the window again with
# why (422)
module GameTables
  module BoardTokens
    class GeneralActionsController < ApplicationController
      include TokenOfPlayer
      include SharesCreatureVitals

      def new; end

      def create
        GeneralActions::Take.new(@token, params.require(:choice), params[:text]).call
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        TurnByTurns::MovementSender.new(@game_table).to_game_master(@token)
        share_the_conditions(@token.character.reload)
        render formats: :turbo_stream
      rescue GeneralActions::Take::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      # A condition it gave (« Esquive »): to the table for a character of a player, to the game master for a companion
      def share_the_conditions(character)
        return CharacterValuesSender.new(character).to_the_table if character.pc?

        send_creature_vitals_to_the_game_master(character)
      end
    end
  end
end
