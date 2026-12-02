module TurnByTurns
  class PlayersInitiatives
    def initialize(game_table, random: Random.new)
      @game_table = game_table
      @random = random
    end

    # Gives the characters rolled for
    def call
      @game_table.participations.player.accepted.includes(:character).filter_map do |participation|
        PlayerInitiative.new(participation, random: @random).call
        participation.character
      rescue PlayerInitiative::NotAwaited
        nil
      end
    end
  end
end
