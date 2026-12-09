# The hit points of an NPC or an enemy (delta) and its temporary hit points (temporary_hit_points_delta), changed by −
# and + in the tab « En jeu » of its window, placed on the board or not (decision of Anthony, 5 December: its character
# keeps them, CharacterVitals; the token only says where it is). The game master of the table only (TableOfGameMaster),
# a creature of the table with hit points; anything else is a 404
module GameTables
  class NpcHitPointsController < ApplicationController
    include TableOfGameMaster
    include TypedHitPoints
    include SharesCreatureVitals

    before_action :set_npc_with_hit_points

    # Under a lock: two quick clicks on − each start from the value the other left
    def update
      saved = @npc.with_lock do
        change_hit_points
        @npc.save
      end
      return head :unprocessable_content unless saved

      share_creature_vitals(@npc)
    end

    private

    def set_npc_with_hit_points
      @npc = @game_table.npcs.find(params[:npc_id])
      raise ActiveRecord::RecordNotFound unless @npc.hit_points
    end

    def change_hit_points
      delta = params[:delta]&.to_i || typed_hit_points_delta
      return @npc.change_hit_points(delta) if delta

      @npc.change_temporary_hit_points(params[:temporary_hit_points_delta].to_i)
    end
  end
end
