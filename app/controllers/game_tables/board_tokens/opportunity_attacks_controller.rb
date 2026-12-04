# An attack of opportunity of a player while another fighter plays, from the window « Réaction » of their card
# (decision of Anthony, 5 December): TurnAttacks::WeaponAttack with opportunity: true (a melee weapon, a creature
# within its reach, the reaction spent). Only the player of the token (TokenOfPlayer). A refused one (on its own turn,
# its reaction used, a target out of reach) shows the window again with why, a 422. A done one goes in the feed,
# takes the hit points at once (to the game master's page) and greys « Réaction » on the card
module GameTables
  module BoardTokens
    class OpportunityAttacksController < ApplicationController
      include TokenOfPlayer
      include GreysReactionButton

      def create
        @result = TurnAttacks::WeaponAttack.new(@token, params.require(:line), params.require(:target),
                                                opportunity: true).call
        send_the_hit_points(@result.target)
        render turbo_stream: reaction_button(@token.reload)
      rescue TurnAttacks::WeaponAttack::Refused, ActionController::ParameterMissing
        @refused = true
        render "game_tables/board_tokens/reactions/new", status: :unprocessable_content
      end

      private

      def send_the_hit_points(target)
        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: target })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
      end
    end
  end
end
