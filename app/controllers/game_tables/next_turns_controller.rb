module GameTables
  class NextTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip
    include PassesTheTurn

    def create
      show_combat_strip(rolled: pass_the_turn(from: params[:from]).presence)
    rescue TurnByTurns::NextTurn::NotRunning
      show_combat_strip
    end
  end
end
