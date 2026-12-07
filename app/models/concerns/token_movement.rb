# How far a token moves on its turn during the turn by turn (decisions of 3 December): its speed, read in the number
# field the grid of the template names (speed_from for a player's character, npc_speed_from for the others), slowed when
# the character carries too much or by the levels of its conditions (exhaustion), 0 while one holds it in place
# (grappled), in whole cells of the map; a move first leaves a condition left by moving (TokenStandingUp). What it
# spent this turn (movement_spent) and whether its next diagonal costs 2 (next_diagonal_doubled) are set back by
# TurnByTurn when its turn starts, and so are the times it dashed (movement_dashes, « Foncer »: its speed once more each
# time, GeneralActionEffects::Dash). No speed: no limit. A creature of the game master counts its moves too, never
# stopped by them (move_as_the_game_master)
module TokenMovement
  extend ActiveSupport::Concern

  included do
    validates :movement_spent, :movement_dashes, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    # A token put on another cell any other way than a player's walk (the game master, the map editor) leaves no trail
    before_save :forget_the_last_walk, if: -> { (column_changed? || row_changed?) && !last_walk_changed? }
  end

  # The cells it walks on its turn, nil when nothing limits it: its speed, once more for each dash of this turn
  def allowance_cells
    speed = speed_cells
    speed * (1 + movement_dashes) if speed
  end

  # Read again from the database, its speed with it (the weight carried may have changed)
  def reload(*)
    remove_instance_variable(:@speed_cells) if defined?(@speed_cells)
    super
  end

  def remaining_cells
    allowance = allowance_cells
    [allowance - movement_spent, 0].max if allowance
  end

  def spend_movement(cells, next_diagonal_doubled:)
    self.movement_spent += cells
    self.next_diagonal_doubled = next_diagonal_doubled
  end

  # During the turns, a player's token moves only on its turn, within what is left of its moves
  def turns_running?
    character.game_table.turn_by_turn&.running? || false
  end

  def its_turn?
    character.game_table.turn_by_turn&.current_board_token_id == id
  end

  # Its moves count on its turn, for any fighter with a speed: a limit for a player's character or a companion; for a
  # creature of the game master, an indicator only (decision of Anthony, 5 December: « vitesse et déplacement mais
  # pas de limitation pour le MJ », « c'est un indicateur »)
  def moves_counted_on_its_turn?
    its_turn? && allowance_cells.present?
  end

  # The game master puts a token straight on a cell, never stopped by its speed. On the turn of one of his creatures,
  # the way there is spent all the same (the cheapest, as a player's), what is left never under 0
  def move_as_the_game_master(column, row)
    walk = [[self.column, self.row], [column, row]]
    arrival = arrival_counted_for_the_game_master(column, row)
    assign_attributes(column:, row:)
    spend_movement(arrival.cost, next_diagonal_doubled: arrival.next_diagonal_doubled) if arrival
    walk if save_on_its_cell
  end

  # Moves a player's token towards a cell: the cells it walked over, nil when no way leads there, its cell is refused
  # or, during the turns, it is no longer its turn. Under the lock of the turn by turn, then of the token (the order of
  # TurnByTurns::NextTurn): the turn read here is the one the move counts in, and two drops at once never spend the
  # same moves twice
  def walk_as_a_player(column, row)
    transaction do
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: character.game_table_id)
      lock!
      on_its_turn = turn_by_turn&.running? || false
      next if on_its_turn && turn_by_turn.current_board_token_id != id

      walk_and_stop(column, row, on_its_turn:)
    end
  end

  # The way of a player's token towards a cell: the cheapest, without crossing a wall, a blocked cell, an enemy nor an
  # NPC (CreaturesInTheWay#way_around_creatures), each cell with what it cost (MapPassage::Steps#way); cut to the last
  # cell it stops on: on its turn, within what is left of its moves, and never on another token (a hidden enemy they
  # cannot see: on the last free cell of the way instead, decision of 27 November, a refusal would let them probe for
  # hidden creatures). nil when no way leads there
  def walk_for_a_player(column, row, on_its_turn:)
    way = way_around_creatures([column, row], next_diagonal_doubled: on_its_turn && next_diagonal_doubled)
    return unless way

    way = within_what_is_left(way) if on_its_turn
    taken = game_map.board_tokens.where.not(id:).pluck(:column, :row).to_set
    way.first(way.rindex { |point| point.cost.zero? || taken.exclude?(point.cell) } + 1)
  end

  # Its speed in whole cells, nil without one. Worked out once (the weight carried reads the whole sheet), again once
  # reloaded
  def speed_cells
    return @speed_cells if defined?(@speed_cells)

    @speed_cells = cells_of_its_speed
  end

  private

  def cells_of_its_speed
    speed = speed_on_the_sheet
    cell_length = character.game_table.grid["cell_length"]
    (speed / cell_length.to_d).floor if speed && cell_length
  end

  # The way is found before it stands up, and a cell taken meanwhile undoes it: a refused move, or one that leaves it on
  # its cell, leaves it prone
  def walk_and_stop(column, row, on_its_turn:)
    walk = walk_for_a_player(column, row, on_its_turn:)
    return unless walk && (walk.size == 1 || leave_the_condition_left_by_moving(spending: on_its_turn))

    # Shown to the game master until the next move of the token (game_rooms/_board_tokens), the cost in cells
    self.last_walk = ({ "cells" => walk.map(&:cell), "cost" => walk.last.cost } if walk.size > 1)
    return walk.map(&:cell) if stop_on(walk.last, spending: on_its_turn)

    raise ActiveRecord::Rollback
  end

  def forget_the_last_walk = self.last_walk = nil

  def within_what_is_left(way)
    left = cells_left_to_walk
    left ? way.take_while { |point| point.cost <= left } : way
  end

  def stop_on(arrival, spending:)
    self.column, self.row = arrival.cell
    spend_movement(arrival.cost, next_diagonal_doubled: arrival.next_diagonal_doubled) if spending
    save_on_its_cell
  end

  def speed_on_the_sheet
    field = speed_field
    return unless field

    value = character.encumbered_value_of(field) || sheet_in_play[field["key"]]
    speed = BigDecimal(value.to_s, exception: false) unless value.nil?
    character.speed_left_by_conditions(speed) if speed
  end

  def speed_field
    game_table = character.game_table
    return field_named(game_table.character_sheet_fields, game_table.grid["speed_from"]) if character.pc?

    field_named(game_table.npc_sheet_fields, game_table.grid["npc_speed_from"])
  end

  # Only on the turn of a creature of the game master, with a speed; nil when no way leads there (it is put there all
  # the same)
  def arrival_counted_for_the_game_master(column, row)
    return if character.pc? || character.companion? || !moves_counted_on_its_turn?

    game_map.passage.way([self.column, self.row], [column, row], next_diagonal_doubled:)&.last
  end

  def field_named(fields, key)
    fields.find { |field| field["key"] == key } if key
  end
end
