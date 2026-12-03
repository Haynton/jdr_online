# How far a token moves on its turn during the turn by turn (decisions of 3 December): its speed, read in the number
# field the grid of the template names (speed_from for a player's character, npc_speed_from for the others), slowed
# when the character carries too much, in whole cells of the map. What it spent this turn (movement_spent) and
# whether its next diagonal costs 2 (next_diagonal_doubled) are set back by TurnByTurn when its turn starts. No speed:
# no limit
module TokenMovement
  extend ActiveSupport::Concern

  included do
    validates :movement_spent, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  end

  # The cells it walks on its turn, nil when nothing limits it. The one place a dash will add to
  def allowance_cells
    speed = speed_on_the_sheet
    cell_length = character.game_table.grid["cell_length"]
    (speed / cell_length.to_d).floor if speed && cell_length
  end

  def remaining_cells
    allowance = allowance_cells
    [allowance - movement_spent, 0].max if allowance
  end

  def spend_movement(cells, next_diagonal_doubled:)
    self.movement_spent += cells
    self.next_diagonal_doubled = next_diagonal_doubled
  end

  private

  def speed_on_the_sheet
    field = speed_field
    return unless field

    value = character.encumbered_value_of(field) || sheet_in_play[field["key"]]
    BigDecimal(value.to_s, exception: false) unless value.nil?
  end

  def speed_field
    game_table = character.game_table
    return field_named(game_table.character_sheet_fields, game_table.grid["speed_from"]) if character.pc?

    field_named(game_table.npc_sheet_fields, game_table.grid["npc_speed_from"])
  end

  def field_named(fields, key)
    fields.find { |field| field["key"] == key } if key
  end
end
