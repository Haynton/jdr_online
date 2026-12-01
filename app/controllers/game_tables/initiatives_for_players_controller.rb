module GameTables
  class InitiativesForPlayersController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      TurnByTurns::PlayersInitiatives.new(@game_table).call
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      show_combat_strip(rolled: "players")
    end
  end
end
