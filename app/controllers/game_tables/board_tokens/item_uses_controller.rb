# The window « Objets » of the card of a player's turn (decisions of Anthony, 4 December): new loads into the
# window the items of the bag and the weapons of the character; create uses one (TurnItems::Use: the action of the
# turn its category spends, one taken away if it is used up, a line in the feed). Only the player of the token whose
# turn it is: anyone else is a 404 (TokenOfPlayer). A refused one (out of its turn, its action used, an item no longer
# in the bag) shows the window again with why, a 422. A used one goes to the card of the player, their inventory and
# the quick sheet of the game master; what it changes of the character to the whole table
module GameTables
  module BoardTokens
    class ItemUsesController < ApplicationController
      include TokenOfPlayer
      include SharesCharacterChanges
      include WaitsForAReaction

      before_action :wait_for_the_game_master_reaction, only: :create

      def new; end

      def create
        service.new(@token, params.require(:item_id)).call
        answer_the_change
      rescue TurnItems::Base::Refused, ActionController::ParameterMissing
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      def service = TurnItems::Use

      def answer_the_change
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        shared = share_the_new_values(@token.character.reload)
        @game_room = GameRoom.new(@participation)
        render turbo_stream: [render_to_string(:create, formats: :turbo_stream), shared].join
      end
    end
  end
end
