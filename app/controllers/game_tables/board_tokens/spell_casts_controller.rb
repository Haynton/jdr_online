# The window « Sorts » of the card of a player's turn (decisions of Anthony, 4 December): new loads into the window
# the spells of the character and its slots left; create casts one (TurnSpells::Cast: the action of the turn its
# casting time spends, the slot chosen, the concentration, a line in the feed). Only the player of the token whose
# turn it is: anyone else is a 404 (TokenOfPlayer). A refused one (out of its turn, its action or its slot used, a
# casting time that is no action of a turn) shows the window again with why, a 422. A cast one goes to the card of the
# player and the quick sheet of the game master; its slots and its concentration to the whole table
module GameTables
  module BoardTokens
    class SpellCastsController < ApplicationController
      include TokenOfPlayer
      include SharesCharacterChanges

      def new; end

      def create
        TurnSpells::Cast.new(@token, params.require(:spell), params[:slot]).call
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        shared = share_the_new_values(@token.character.reload)
        render turbo_stream: [render_to_string(:create, formats: :turbo_stream), shared].join
      rescue TurnSpells::Cast::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end
    end
  end
end
