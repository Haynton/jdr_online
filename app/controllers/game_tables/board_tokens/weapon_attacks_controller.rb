# A weapon attack of a player on their turn (decisions of Anthony, 4 December), from the window « Attaquer » of the
# card of their turn: new loads into the window the weapons they hold and the creatures each reaches, worked out when
# it opens (TurnAttacks::Targets); create attacks (TurnAttacks::WeaponAttack). Only the player of the token whose turn
# it is: anyone else is a 404 (BoardToken#movable_by?, the game master included: they roll their creatures from the
# quick sheet). A refused attack (out of its turn, its action used, a target out of reach) shows the window again with
# why, a 422. A done one goes in the feed of the table, takes the hit points at once (to the game master's page) and
# spends the action of the turn (to the card of the player and the quick sheet of the game master)
module GameTables
  module BoardTokens
    class WeaponAttacksController < ApplicationController
      include BoardMapOfTable
      include VariesOnTurboFrame

      layout false
      before_action :set_player_and_token

      def new
        @lines = CharacterSheets::WeaponAttacks.new(@token.character).call
      end

      def create
        @result = TurnAttacks::WeaponAttack.new(@token, params.require(:line), params.require(:target)).call
        send_the_changes
        render formats: :turbo_stream
      rescue TurnAttacks::WeaponAttack::Refused, ActionController::ParameterMissing
        @lines = CharacterSheets::WeaponAttacks.new(@token.character).call
        @refused = true
        render :new, status: :unprocessable_content
      end

      private

      def set_player_and_token
        @participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound if @participation.game_master?

        @game_table = @participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound unless @token.movable_by?(@participation)
      end

      def send_the_changes
        target = @result.target
        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: target })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
      end
    end
  end
end
