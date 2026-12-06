# A spell cast out of the turn by a player while another fighter plays, from the window « Réaction » of their card
# (decision of Anthony, 5 December): TurnSpells::Cast with out_of_turn: true (its reaction and its slot spent, its
# line in the feed). Only the player of the token (TokenOfPlayer). A refused one shows the window again with why, a
# 422. A cast one greys « Réaction » on the card; its slots and its concentration go to the whole table
module GameTables
  module BoardTokens
    class ReactionCastsController < ApplicationController
      include TokenOfPlayer
      include GreysReactionButton
      include SharesCharacterChanges

      def create
        TurnSpells::Cast.new(@token, params.require(:spell), params[:slot], out_of_turn: true).call
        shared = share_the_new_values(@token.character.reload)
        render turbo_stream: [reaction_button(@token.reload), shared].join
      rescue TurnSpells::Cast::Refused, ActionController::ParameterMissing
        @refused = true
        render "game_tables/board_tokens/reactions/new", status: :unprocessable_content
      end
    end
  end
end
