module SheetTemplates
  # The length of a cell of the maps (character_fields.grid: cell_length, unit), when the template says it: a positive
  # number and the short name of its unit in the words of the game (« m », « ft »). The board counts its moves in cells
  # and shows them in this distance (decision of 27 November); a map may later give its own. It may also name the
  # number field of the speed, on the sheet (speed_from) and on the sheet of an NPC (npc_speed_from): during the
  # turns, a token moves that far on its turn (decision of 3 December); without it, no limit
  class GridCheck < Check
    UNIT_MAX_LENGTH = 10
    REQUIRED_PARAMETERS = %w[cell_length unit].freeze
    SPEED_PARAMETERS = { "speed_from" => "character_fields", "npc_speed_from" => "npc_fields" }.freeze

    def call
      grid = @sheet_template.character_fields.to_h["grid"]
      return [] if grid.nil?
      return [[:invalid_grid, { count: UNIT_MAX_LENGTH }]] unless valid?(grid)

      speed_field_errors(grid)
    end

    private

    def valid?(grid)
      grid.is_a?(Hash) && (grid.keys - SPEED_PARAMETERS.keys).sort == REQUIRED_PARAMETERS &&
        positive_number?(grid["cell_length"]) && short_name?(grid["unit"])
    end

    def speed_field_errors(grid)
      SPEED_PARAMETERS.filter_map do |parameter, part|
        key = grid[parameter]
        next if key.nil? || number_field?(part, key)

        [:invalid_grid_speed_field, context(part).merge(key: key.to_s)]
      end
    end

    def number_field?(part, key)
      fields_of(part).any? { |field| field["key"] == key && field["type"] == "number" }
    end

    def positive_number?(value)
      value.is_a?(Numeric) && value.positive?
    end

    def short_name?(value)
      value.is_a?(String) && value.strip.length.between?(1, UNIT_MAX_LENGTH)
    end
  end
end
