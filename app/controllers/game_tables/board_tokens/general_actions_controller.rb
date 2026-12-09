# A general action of a player on their turn, from the window « Actions », or a stance of their character (the rage);
# a refused one shows the window again with why (422)
module GameTables
  module BoardTokens
    class GeneralActionsController < ApplicationController
      include TokenOfPlayer
      include SharesConditions
      include WaitsForAReaction

      before_action :wait_for_the_game_master_reaction, only: :create

      def new; end

      def create
        stance = take(params.require(:choice))
        @token.reload
        share_the_stance if stance
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        TurnByTurns::MovementSender.new(@game_table).after_player_drop(@token)
        share_the_conditions(@token.character.reload)
        render formats: :turbo_stream
      rescue GeneralActions::Take::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      # The general action, or the stance it names; true for a stance
      def take(choice)
        stance = GeneralActions::TakeStance.chosen?(choice)
        (stance ? GeneralActions::TakeStance : GeneralActions::Take).new(@token, choice, params[:text]).call
        stance
      end

      # Its uses, its defenses and its state on every page of the table, as when it is taken from « Ma fiche »
      def share_the_stance
        character = @token.character
        streams = render_to_string(partial: "game_tables/character_vitals/streams", formats: [:turbo_stream],
                                   locals: { character: })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, content: streams)
        TurnByTurns::TurnCardSender.to_player_of(character)
      end
    end
  end
end
