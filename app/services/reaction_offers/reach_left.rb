module ReactionOffers
  # A creature of the game master moved during the turns (decision of Anthony, 9 December: offered after the move):
  # each player's character whose melee reach its way leaves may answer with an attack of opportunity. A line
  # « reach_left » for the game master alone keeps the last cell where the creature was still within reach, where the
  # attack is measured from (TurnAttacks::WeaponAttack), and waits for the player (Offer). A hidden creature, which the
  # players do not see, leaves no one's reach
  class ReachLeft
    Cell = Data.define(:column, :row)

    def initialize(token, from)
      @token = token
      @from = from
      @game_table = token.character.game_table
      @cell_length = @game_table.grid["cell_length"].to_d
    end

    def call
      # Without a grid in numbers, no reach to measure
      return unless hostile_creature? && @game_table.turn_by_turn&.running? && @cell_length.positive?

      cells = walked_cells
      watchers.each do |watcher|
        left = last_cell_in_reach(watcher, cells)
        offer(watcher, left) if left
      end
    end

    private

    def hostile_creature?
      character = @token.character
      !character.pc? && !character.companion? && !@token.hidden? && @token.hit_points.present?
    end

    # The way it took: the cheapest, as its moves are counted, straight there when none leads there
    def walked_cells
      to = [@token.column, @token.row]
      way = @token.game_map.passage.way(@from, to)
      cells = way ? [@from] + way.map(&:cell) : [@from, to]
      cells.map { |column, row| Cell.new(column:, row:) }
    end

    def watchers
      @token.game_map.board_tokens.includes(:character).where.not(id: @token.id)
            .select { |token| token.character.pc? && Choices.new(token, trigger:).any? }
    end

    # The cell it stood on before a step out of the reach of the watcher, nil when it never left it
    def last_cell_in_reach(watcher, cells)
      reaches = reach_test(watcher)
      cells.each_cons(2).find { |before, after| reaches.call(before) && !reaches.call(after) }&.first
    end

    def reach_test(watcher)
      lines = Choices.new(watcher, trigger:).opportunity_lines.map(&:first)
      reaches = lines.map { |line| TurnAttacks::Reach.new(line, @cell_length) }
      lambda do |cell|
        distance = TurnAttacks::GridDistance.between(watcher, cell, @cell_length)
        reaches.any? { |reach| reach.status(distance) == :normal }
      end
    end

    def offer(watcher, cell)
      line = ChatMessage.record_event(@game_table, ReactionTriggers::LeavesReach::EVENT_KEY,
                                      game_master_only: true, creature: @token.displayed_name,
                                      creature_token_id: @token.id, target: watcher.numbered_name,
                                      target_token_id: watcher.id, left_column: cell.column, left_row: cell.row)
      Offer.new(line).call
    end

    def trigger = ReactionTriggers::LeavesReach::KEY
  end
end
