# « Autre réaction » of the window « Réaction »: the reaction a player describes in their own words while another
# fighter plays (GeneralActions::React), its line in the feed for the game master. Only the player of the token
# (TokenOfPlayer); a refused one shows the window again with why, a 422. A done one greys « Réaction » on the card
module GameTables
  module BoardTokens
    class DescribedReactionsController < ApplicationController
      include TokenOfPlayer
      include GreysReactionButton

      def create
        GeneralActions::React.new(@token, params[:text]).call
        TurnByTurns::TurnCardSender.to_player_of(@token.character)
        render turbo_stream: reaction_button(@token.reload)
      rescue GeneralActions::React::Refused
        @refused = true
        render "game_tables/board_tokens/reactions/new", status: :unprocessable_content
      end
    end
  end
end
