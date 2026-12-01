module GameTables
  class InitiativesForPlayersController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      rolled = TurnByTurns::PlayersInitiatives.new(@game_table).call
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      TurnByTurns::StripSender.new(@game_table).to_players
      show_combat_strip(rolled: rolled.map { |character| CombatStrip.place_key(character, nil) }.join(" "))
    end
  end
end
