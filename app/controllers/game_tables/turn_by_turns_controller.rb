module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      turn_by_turn = TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      show_combat_strip(rolled: ("creatures" if turn_by_turn.with_initiative))
    rescue ActiveRecord::RecordInvalid
      show_combat_strip
    end

    def destroy
      @game_table.turn_by_turn&.destroy!
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      show_combat_strip
    end
  end
end
