module RollRequests
  # The creatures of the board the game master may ask a roll of: those whose token is on the map shown, each once
  class BoardCreatures
    def initialize(game_table)
      @game_table = game_table
    end

    def all
      tokens = @game_table.board_game_map&.board_tokens&.includes(character: { avatar_attachment: :blob }).to_a
      tokens.map(&:character).compact.reject(&:pc?).uniq.sort_by(&:name)
    end
  end
end
