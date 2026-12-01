module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      turn_by_turn = TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      tell_the_players
      show_combat_strip(rolled: ("creatures" if turn_by_turn.with_initiative))
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      # Already started, or started by a second click at the same moment: the strip of the one which won
      show_combat_strip
    end

    def update
      shown_characters = TurnByTurns::Ready.new(@game_table).call
      BoardTokensSender.new(@game_table).call(shown_characters)
      tell_the_players
      show_combat_strip(rolled: "players")
    rescue TurnByTurns::Ready::NotPreparing
      show_combat_strip
    end

    def destroy
      shown_characters = TurnByTurns::Ending.new(@game_table).call
      BoardTokensSender.new(@game_table).call(shown_characters) if shown_characters.any?
      tell_the_players
      show_combat_strip
    end

    private

    def tell_the_players
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      TurnByTurns::StripSender.new(@game_table).to_players
    end
  end
end
