module TurnAttacks
  # How far a token is from another on the grid, in the unit of the template (cell_length: 1,5 m), counted like the
  # moves: every second diagonal cell counts double. Shared by the targets of a player's weapon (Targets) and of a
  # creature of the game master (CreatureTargets)
  module GridDistance
    def self.between(from, to, cell_length)
      shorter, longer = [(to.column - from.column).abs, (to.row - from.row).abs].minmax
      (longer + (shorter / 2)) * cell_length.to_d
    end
  end
end
