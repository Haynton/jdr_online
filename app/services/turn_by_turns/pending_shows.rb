module TurnByTurns
  # The tokens the game master showed during the preparation: in the order, still hidden from the players until the
  # preparation ends (« Prêt », or « Annuler »: the game master asked for them to be shown)
  class PendingShows
    def initialize(game_table)
      @game_table = game_table
    end

    # Gives the characters whose tokens the players see now, for the board to send them
    def call
      Order.new(@game_table).fighters.where(hidden: true).includes(:character).map do |token|
        token.update!(hidden: false)
        token.character
      end
    end
  end
end
