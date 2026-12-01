module GameTables
  class NextTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      TurnByTurns::NextTurn.new(@game_table).call(from: params[:from])
      TurnByTurns::StripSender.new(@game_table).to_players
      show_combat_strip
    rescue TurnByTurns::NextTurn::NotRunning, TurnByTurns::NextTurn::WaitingForRolls
      show_combat_strip
    end
  end
end
