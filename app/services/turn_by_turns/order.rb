module TurnByTurns
  class Order
    class InvalidOrder < StandardError; end

    def initialize(game_table)
      @game_table = game_table
    end

    def fighters
      board_map = @game_table.board_game_map
      return BoardToken.none unless board_map

      board_map.board_tokens.where.not(turn_position: nil).reorder(:turn_position, :id)
    end

    def sort_by_rolls
      renumber(fighters.to_a.sort_by.with_index { |token, index| roll_order_key(token, index) })
    end

    # A roll arriving later: the token alone slips before the first fighter with a lower roll, or without one yet;
    # the others keep their places (an order changed by the game master stays)
    def place_by_roll(token)
      others = fighters.where.not(id: token.id).to_a
      index = others.index { |other| other.initiative.nil? || other.initiative < token.initiative } || others.size
      renumber(others.insert(index, token))
    end

    def reorder(token_ids)
      tokens = fighters.index_by(&:id)
      ids = token_ids.map(&:to_i)
      raise InvalidOrder unless ids.sort == tokens.keys.sort

      renumber(ids.map { |id| tokens.fetch(id) })
    end

    private

    # Those who rolled first, the highest first; on the same roll, or without one, the order they had
    def roll_order_key(token, index)
      [token.initiative ? 0 : 1, -token.initiative.to_i, index]
    end

    def renumber(tokens)
      tokens.each_with_index do |token, position|
        token.update_columns(turn_position: position) unless token.turn_position == position
      end
    end
  end
end
