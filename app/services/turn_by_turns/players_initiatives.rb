module TurnByTurns
  class PlayersInitiatives
    def initialize(game_table, random: Random.new)
      @game_table = game_table
      @random = random
    end

    def call
      @game_table.participations.player.accepted.each do |participation|
        PlayerInitiative.new(participation, random: @random).call
      rescue PlayerInitiative::NotAwaited
        next
      end
    end
  end
end
