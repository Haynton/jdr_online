module GameTables
  # « Lancer pour eux » of the panel of the initiatives of the game master (game_rooms/_initiative_tracker, decision of
  # Anthony, 5 December): during the preparation, the server rolls for the players who have not rolled yet
  # (TurnByTurns::PlayersInitiatives), and the turns wait for « Prêt » as before
  class PlayersInitiativesController < ApplicationController
    include TableOfGameMaster
    include ShowsCombatStrip

    def create
      rolled = rolled_place_keys
      tell_the_table(rolled)
      show_combat_strip(rolled:)
    end

    private

    # Started or ended meanwhile (another tab of the game master): nobody is rolled for
    def rolled_place_keys
      return "" unless @game_table.turn_by_turn&.preparing?

      rolled_characters = TurnByTurns::PlayersInitiatives.new(@game_table).call
      rolled_characters.map { |character| CombatStrip.place_key(character, nil) }.join(" ")
    end

    # The windows of the players rolled for close; the strips of everyone, the other tabs of the game master too
    def tell_the_table(rolled)
      TurnByTurns::InitiativePromptsSender.new(@game_table).call
      strips = TurnByTurns::StripSender.new(@game_table)
      strips.to_game_master(rolled:)
      strips.to_players
    end
  end
end
