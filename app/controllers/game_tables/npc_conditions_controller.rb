# The conditions of an NPC or an enemy (FighterConditions), added and removed from the tab « En jeu » of its window,
# placed on the board or not: on its character, as its hit points (GameTables::NpcHitPointsController). The game
# master of the table only (TableOfGameMaster), a creature of the table; a key the template does not declare is
# refused
module GameTables
  class NpcConditionsController < ApplicationController
    include TableOfGameMaster
    include SharesCreatureVitals

    around_action :hold_the_creature
    before_action { @npc = @game_table.npcs.lock.find(params[:npc_id]) }

    def create
      @npc.add_condition(params[:key].to_s, source_id: params[:source_id])
      save_and_share
    end

    # One level up or down (exhaustion)
    def update
      @npc.change_condition_level(params[:key].to_s, params[:step].to_i.clamp(-1, 1))
      save_and_share
    end

    def destroy
      @npc.remove_condition(params[:key].to_s)
      save_and_share
    end

    private

    # Under a lock, like its hit points: two quick changes each start from the list the other left
    def hold_the_creature(&)
      Character.transaction(&)
    end

    def save_and_share
      return head(:unprocessable_content) unless @npc.save

      share_creature_vitals(@npc)
    end
  end
end
