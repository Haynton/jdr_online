module ReactionOffers
  # A player's character walked on its turn (decision of Anthony, 9 December: the same rule as for the players): each
  # creature of the game master whose melee reach its way leaves may strike it. A line « creature_reach_left » for the
  # game master alone keeps the last cell where the character was still within reach, where the attack is measured
  # from (TurnAttacks::CreatureTargets), and the round: it waits during this turn only. The gold card of the game
  # master shows while one waits (game_rooms/_make_react). A creature hidden from the players reacts too: the game
  # master sees it
  class CreatureReachLeft
    EVENT_KEY = "creature_reach_left".freeze

    def initialize(token, walk)
      @token = token
      @walk = walk
      @game_table = token.character.game_table
      @cell_length = @game_table.grid["cell_length"].to_d
    end

    def call
      return unless measured?

      cells = @walk.map { |column, row| ReachLeft::Cell.new(column:, row:) }
      offered = creatures.filter_map do |creature|
        left = last_cell_in_reach(creature, cells)
        record(creature, left, @game_table.turn_by_turn.round) if left
      end
      Screens.new(@game_table).make_react if offered.any?
    end

    private

    # Without a grid in numbers, no reach to measure
    def measured?
      @token.character.pc? && @game_table.turn_by_turn&.running? && @cell_length.positive?
    end

    def creatures
      @token.game_map.board_tokens.includes(:character).where.not(id: @token.id).select do |token|
        character = token.character
        !character.pc? && !character.companion? && standing?(token)
      end
    end

    # At 0 hit points it no longer strikes; a creature whose template counts none always may
    def standing?(token)
      hit_points = token.hit_points
      hit_points.nil? || hit_points["current"].to_i.positive?
    end

    def last_cell_in_reach(creature, cells)
      reaches = melee_reaches(creature)
      return if reaches.empty?

      in_reach = ->(cell) { reaches.any? { |reach| reach.status(distance(creature, cell)) == :normal } }
      cells.each_cons(2).find { |before, after| in_reach.call(before) && !in_reach.call(after) }&.first
    end

    # Its attacks with a reach in numbers, struck in melee alone (a thrown weapon too)
    def melee_reaches(creature)
      creature.creature_attacks.filter_map do |attack, _index|
        next unless attack["reach"].is_a?(Numeric)

        TurnAttacks::Reach.new({ "reach" => attack["reach"] }, @cell_length)
      end
    end

    def distance(creature, cell) = TurnAttacks::GridDistance.between(cell, creature, @cell_length)

    def record(creature, cell, round)
      ChatMessage.record_event(@game_table, EVENT_KEY, game_master_only: true, creature: creature.numbered_name,
                                                       creature_token_id: creature.id, target: @token.numbered_name,
                                                       target_token_id: @token.id, left_column: cell.column,
                                                       left_row: cell.row, round:, reaction: AWAITED)
    end
  end
end
