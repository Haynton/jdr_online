# The hit points of an NPC or an enemy on the board, changed by − and + in its quick sheet (decision of Anthony,
# 2 December: saved, like those of a player; TokenHitPoints), and its temporary hit points (temporary_hit_points_delta,
# kept by its character). The game master only: anyone else, a player's token or a token off the board is a 404. The
# new value goes at once to the pages of the game master, its window and all its tokens (SharesCreatureVitals; the
# players see neither the hit points of a creature nor the ring of its portrait, CombatStripHelper#combat_gauge_shown?).
# Its window changes them by its character (GameTables::NpcHitPointsController)
module GameTables
  module BoardTokens
    class HitPointsController < ApplicationController
      include BoardMapOfTable
      include SharesCreatureVitals
      include TypedHitPoints

      before_action :set_game_master_and_token

      # Under a lock on its character: two quick clicks on − each start from the value the other left
      def update
        saved = @token.character.with_lock do
          change_hit_points
          @token.save_hit_points
        end
        return head :unprocessable_content unless saved

        share_creature_vitals(@token.character)
      end

      private

      def change_hit_points
        delta = params[:delta]&.to_i || typed_hit_points_delta
        return @token.change_hit_points(delta) if delta

        @token.change_temporary_hit_points(params[:temporary_hit_points_delta].to_i)
      end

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
