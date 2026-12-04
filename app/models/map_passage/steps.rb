class MapPassage
  # The moves of a player's token (decisions of 27 November and 3 December), one step to one of the eight cells
  # around: never into a blocked cell nor across a blocked side. A diagonal step with both ways around its corner free
  # costs 1 and 2 in turn (every second diagonal costs 2, the alternation going on over the turn); around the corner
  # of a wall (only one way free) it costs 2 and the next diagonal costs 1; refused when neither way is free. Twin of
  # map_editor/board_moves.js: changing one is changing the other. Part of MapPassage (its blocked cells and sides)
  module Steps
    # The eight cells around a cell, the straight steps first: among ways of the same cost, the straightest is taken
    STEP_OFFSETS = (NEIGHBOUR_OFFSETS + [[1, 1], [1, -1], [-1, 1], [-1, -1]]).freeze
    CORNER_DIAGONAL_COST = 2
    # What a step costs, and whether the next diagonal step will cost 2
    Step = Data.define(:cost, :next_diagonal_doubled)
    # A cell of a way: what it cost to get there, and whether the next diagonal step costs 2
    WayPoint = Data.define(:cell, :cost, :next_diagonal_doubled)

    # One step to a neighbouring cell, nil when it is refused
    def step(from, to, next_diagonal_doubled: false)
      return if blocked_cell?(to)
      return straight_step(from, to, next_diagonal_doubled) if from[0] == to[0] || from[1] == to[1]

      diagonal_step(from, to, next_diagonal_doubled)
    end

    def step_cost(from, to, next_diagonal_doubled: false)
      step(from, to, next_diagonal_doubled:)&.cost
    end

    # The cells of the cheapest way from a cell to another, both included, each with what it cost to get there; nil
    # when no way leads there
    def way(from, to, next_diagonal_doubled: false)
      cheapest_way(from, to, next_diagonal_doubled)
    end

    # The cost of the cheapest way from a cell to another, nil when no way leads there
    def path_cost(from, to, next_diagonal_doubled: false)
      way(from, to, next_diagonal_doubled:)&.last&.cost
    end

    # The cells of the cheapest way from a cell to another, both included, nil when no way leads there
    def path(from, to, next_diagonal_doubled: false)
      way(from, to, next_diagonal_doubled:)&.map(&:cell)
    end

    private

    def straight_step(from, to, next_diagonal_doubled)
      Step.new(cost: 1, next_diagonal_doubled:) if side_open?(from, to)
    end

    def diagonal_step(from, to, next_diagonal_doubled)
      corners = [[to[0], from[1]], [from[0], to[1]]]
      open_ways = corners.count { |corner| way_around_open?(from, corner, to) }
      return if open_ways.zero?
      return Step.new(cost: CORNER_DIAGONAL_COST, next_diagonal_doubled: false) if open_ways == 1

      Step.new(cost: next_diagonal_doubled ? 2 : 1, next_diagonal_doubled: !next_diagonal_doubled)
    end

    # The way points of the cheapest way. Searched over the cell and the alternation of the diagonals together (a cell
    # reached for the same cost costs more after it when its next diagonal costs 2), taken by increasing cost (each
    # cost a whole number, Dial's algorithm), each one remembering the one it was reached from
    def cheapest_way(from, to, next_diagonal_doubled)
      start = [from, next_diagonal_doubled]
      search = { best_costs: { start => 0 }, previous: {}, states_by_cost: [[start]] }
      search[:states_by_cost].each_with_index do |states, cost|
        Array(states).each do |state|
          return way_back(search, state) if state.first == to

          reach_neighbours(state, cost, search) if search[:best_costs][state] == cost
        end
      end
      nil
    end

    def way_back(search, arrival)
      states = [arrival]
      states.unshift(search[:previous][states.first]) while search[:previous].key?(states.first)
      states.map do |cell, next_diagonal_doubled|
        WayPoint.new(cell:, cost: search[:best_costs][[cell, next_diagonal_doubled]], next_diagonal_doubled:)
      end
    end

    def reach_neighbours(state, cost, search)
      steps_from(state).each do |neighbour, next_step|
        reached = cost + next_step.cost
        next if search[:best_costs].fetch(neighbour, Float::INFINITY) <= reached

        search[:best_costs][neighbour] = reached
        search[:previous][neighbour] = state
        (search[:states_by_cost][reached] ||= []) << neighbour
      end
    end

    def steps_from(((column, row), next_diagonal_doubled))
      STEP_OFFSETS.filter_map do |column_offset, row_offset|
        neighbour = [column + column_offset, row + row_offset]
        next unless inside?(neighbour)

        next_step = step([column, row], neighbour, next_diagonal_doubled:)
        [[neighbour, next_step.next_diagonal_doubled], next_step] if next_step
      end
    end

    def way_around_open?(from, corner, to)
      !blocked_cell?(corner) && side_open?(from, corner) && side_open?(corner, to)
    end

    def blocked_cell?(cell)
      @blocked_cell_set ||= blocked_cells.to_set
      @blocked_cell_set.include?(cell)
    end

    def side_open?(cell, neighbour)
      @blocked_side_set ||= blocked_sides.to_set
      !@blocked_side_set.include?([cell, neighbour].map { |position| position.join(",") }.sort.join("|"))
    end

    def inside?((column, row))
      column.between?(0, @columns - 1) && row.between?(0, @rows - 1)
    end
  end
end
