# The window « Réaction » of the card of a player while another fighter plays (decision of Anthony, 5 December):
# loaded into its frame when « Réaction » is clicked, the attack of opportunity with each melee weapon against the
# creatures within reach, worked out at that moment (TurnAttacks::Targets), and the spells cast out of the turn
# (ReactionOffers::Choices). Only the player of the token (TokenOfPlayer): anyone else is a 404
module GameTables
  module BoardTokens
    class ReactionsController < ApplicationController
      include TokenOfPlayer

      def new; end
    end
  end
end
