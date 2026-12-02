module GameTables
  class NextTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    # A player rolled for on the way (a reinforcement still awaited, TurnByTurns::NextTurn): their window to roll
    # closes, and the game master sees their roll a moment, like the others
    def create
      next_turn = TurnByTurns::NextTurn.new(@game_table)
      next_turn.call(from: params[:from])
      rolled = next_turn.rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
      TurnByTurns::InitiativePromptsSender.new(@game_table).call if rolled.present?
      send_the_strips(rolled)
      show_combat_strip(rolled: rolled.presence)
    rescue TurnByTurns::NextTurn::NotRunning
      show_combat_strip
    end

    private

    def send_the_strips(rolled)
      strips = TurnByTurns::StripSender.new(@game_table)
      strips.to_game_master(rolled: rolled.presence)
      strips.to_players
    end
  end
end
