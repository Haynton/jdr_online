# The hit points of an NPC or an enemy on the board, changed by − and + in its quick sheet (decision of Anthony,
# 2 December: saved, like those of a player; TokenHitPoints). The game master only: anyone else, a player's token or a
# token off the board is a 404. The new value goes at once to the pages of the game master (GameTableChannel, the
# audience of the game master: the players see neither the hit points of a creature nor the ring of its portrait,
# CombatStripHelper#combat_gauge_shown?)
module GameTables
  module BoardTokens
    class HitPointsController < ApplicationController
      include BoardMapOfTable

      before_action :set_game_master_and_token

      def update
        @token.change_hit_points(params[:delta].to_i)
        return head :unprocessable_content unless @token.save_hit_points

        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: @token })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
        render turbo_stream: streams
      end

      private

      def set_game_master_and_token
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound if @token.character.pc? || @token.hit_points.nil?
      end
    end
  end
end
