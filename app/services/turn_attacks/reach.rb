module TurnAttacks
  # How far a weapon strikes a target (decision of 4 December), from a line of CharacterSheets::WeaponAttacks, in the
  # unit of the grid of the template (cell_length: 1,5 m, 5 ft): :normal within its reach in melee (one cell, or its
  # reach: a halberd) or its normal range when shot or thrown, :long up to its long range (the mode of the dice of the
  # template at long range, disadvantage), :out beyond. A ranged weapon without range in numbers (a copy made before
  # the catalog had them) is never out of range, like a token without speed is never limited
  class Reach
    STATUSES = %i[normal long out].freeze

    def initialize(line, cell_length)
      @line = line
      @cell_length = cell_length.to_d
    end

    def status(distance)
      return :normal if !@line["ranged"] && distance <= melee_reach
      return :normal if @line["ranged"] && @line["range_normal"].nil?

      range_status(distance)
    end

    private

    def melee_reach
      [@line["reach"].to_d, @cell_length].max
    end

    def range_status(distance)
      normal = @line["range_normal"]
      return :out unless normal
      return :normal if distance <= normal.to_d

      distance <= @line["range_long"].to_d ? :long : :out
    end
  end
end
