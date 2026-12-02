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
      locked { renumber(fighters.to_a.sort_by.with_index { |token, index| roll_order_key(token, index) }) }
    end

    # A roll arriving later: the token alone slips before the first fighter with a lower roll, or without one yet;
    # the others keep their places (an order changed by the game master stays). after: the fighter whose turn it is,
    # for a reinforcement, which slips only among those who have not played yet this round
    def place_by_roll(token, after: nil)
      locked do
        others = fighters.where.not(id: token.id).to_a
        start = after && others.index(after) ? others.index(after) + 1 : 0
        index = others.drop(start).index { |other| other.initiative.nil? || other.initiative < token.initiative }
        renumber(others.insert(index ? start + index : others.size, token))
      end
    end

    # Right after the fighter whose turn it is, or at the end without one
    def place_after(token, other)
      locked do
        others = fighters.where.not(id: token.id).to_a
        index = other && others.index(other)
        renumber(others.insert(index ? index + 1 : others.size, token))
      end
    end

    def remove(token)
      locked do
        token.update_columns(turn_position: nil, initiative: nil)
        renumber(fighters.to_a)
      end
    end

    def reorder(token_ids)
      locked do
        tokens = fighters.index_by(&:id)
        ids = token_ids.map(&:to_i)
        raise InvalidOrder unless ids.sort == tokens.keys.sort

        renumber(ids.map { |id| tokens.fetch(id) })
      end
    end

    private

    # One change of the order at a time: the order is read, then written again, under the lock of the turn by turn
    # (read afresh: locking reloads it, which must not drop a change the caller is making on its own copy)
    def locked(&)
      turn_by_turn = TurnByTurn.find_by(game_table_id: @game_table.id)
      turn_by_turn ? turn_by_turn.with_lock(&) : yield
    end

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
