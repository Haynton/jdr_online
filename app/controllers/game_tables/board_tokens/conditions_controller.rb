# The conditions of an NPC or an enemy on the board (decision of Anthony, 2 December: saved, like its hit points;
# FighterConditions), added and removed by the game master from its quick sheet: on its token for a copy, on its
# character for one of a kind (BoardToken#conditions_holder). The game master only: anyone else, a player's token or
# a token off the board is a 404; a key the template does not declare is refused. The new list goes to the pages of
# the game master alone, its window and all its tokens, like the hit points of a creature (SharesCreatureVitals)
module GameTables
  module BoardTokens
    class ConditionsController < ApplicationController
      include BoardMapOfTable
      include SharesCreatureVitals

      around_action :hold_the_creature
      before_action :set_game_master_and_token

      def create
        @token.conditions_holder.add_condition(params[:key].to_s, source_id: params[:source_id])
        save_and_share
      end

      # One level up or down (exhaustion)
      def update
        @token.conditions_holder.change_condition_level(params[:key].to_s, params[:step].to_i.clamp(-1, 1))
        save_and_share
      end

      def destroy
        @token.conditions_holder.remove_condition(params[:key].to_s)
        save_and_share
      end

      private

      def set_game_master_and_token
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound if @token.character.pc?

        @token.conditions_holder.lock!
      end

      # Under a lock, like its hit points: two quick changes each start from the list the other left
      def hold_the_creature(&)
        Character.transaction(&)
      end

      def save_and_share
        return head(:unprocessable_content) unless @token.conditions_holder.save

        share_creature_vitals(@token.character)
      end
    end
  end
end
