module GameTables
  class InitiativesForPlayersController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      characters = TurnByTurns::PlayersInitiatives.new(@game_table).call
      rolled = characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      strips = TurnByTurns::StripSender.new(@game_table)
      strips.to_game_master(rolled:)
      strips.to_players
      show_combat_strip(rolled:)
    end
  end
end
