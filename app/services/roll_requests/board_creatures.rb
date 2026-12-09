module RollRequests
  # The creatures of the board the game master may ask a roll of: those whose token is on the map shown, each once
  class BoardCreatures
    def initialize(game_table)
      @game_table = game_table
    end

    def all
      tokens.map(&:character).uniq.sort_by { |creature| [creature.name, name_of(creature)] }
    end

    # Its name with the number of its token when several share it (« Guerrier hobgobelin 2 »), as the board shows it
    def name_of(creature)
      tokens.find { |token| token.character_id == creature.id }&.numbered_name || creature.name
    end

    private

    def tokens
      @tokens ||= @game_table.board_game_map&.board_tokens&.includes(character: { avatar_attachment: :blob }).to_a
                             .select { |token| token.character && !token.character.pc? }
    end
  end
end
