module GameTables
  class TurnByTurnsController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      turn_by_turn = TurnByTurns::Starter.new(@game_table, with_initiative: params[:with_initiative] == "true").call
      rolled = ("creatures" if turn_by_turn.with_initiative)
      tell_the_table(rolled:)
      show_combat_strip(rolled:)
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      # Already started, or started by a second click at the same moment: the strip of the one which won
      show_combat_strip
    end

    def update
      ready = TurnByTurns::Ready.new(@game_table)
      BoardTokensSender.new(@game_table).call(ready.call)
      rolled = ready.rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
      tell_the_table(rolled:)
      show_combat_strip(rolled:)
    rescue TurnByTurns::Ready::NotPreparing
      show_combat_strip
    end

    def destroy
      shown_characters = TurnByTurns::Ending.new(@game_table).call
      BoardTokensSender.new(@game_table).call(shown_characters) if shown_characters.any?
      tell_the_table
      show_combat_strip
    end

    private

    # The players, and the other tabs or devices of the game master: this one gets the answer
    def tell_the_table(rolled: nil)
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      strips = TurnByTurns::StripSender.new(@game_table)
      strips.to_game_master(rolled:)
      strips.to_players
    end
  end
end
