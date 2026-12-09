# « Lance un sort » on the card of a creature (decision of Anthony, 9 December: the game master triggers the
# Counterspell): the players whose character may counter it are offered their reaction (ReactionOffers::InRange). The
# game master only, a creature on the board: anything else is a 404. Answered in a bubble: who may react, or nobody
module GameTables
  module BoardTokens
    class SpellAnnouncementsController < ApplicationController
      include BoardMapOfTable
      include AnswersInTheRoom

      def create
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        set_board_map
        token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound if token.character.pc?

        offer = ReactionOffers::InRange.new(token, ReactionTriggers::SpellCast::KEY)
        names = offer.reacting_tokens.map(&:numbered_name)
        offer.call
        answer_in_the_room(**announced_message(names))
      end

      private

      def announced_message(names)
        return { alert: t(".nobody") } if names.empty?

        { notice: t(".offered", names: names.to_sentence) }
      end
    end
  end
end
