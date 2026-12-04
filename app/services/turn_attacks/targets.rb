module TurnAttacks
  # The creatures a fighter may attack with a weapon (decision of 4 December): every NPC and enemy shown on the board
  # with hit points, nearest first, each with its distance in the unit of the grid and how the weapon reaches it
  # (Reach). The distance is counted on the grid like the moves: every second diagonal cell counts double
  class Targets
    Target = Data.define(:token, :distance, :status) do
      def reachable?
        status != :out
      end
    end

    def initialize(attacker)
      @attacker = attacker
      @cell_length = attacker.character.game_table.grid["cell_length"].to_d
    end

    def call(line)
      reach = Reach.new(line, @cell_length)
      creatures.map do |token|
        distance = distance_to(token)
        Target.new(token:, distance:, status: reach.status(distance))
      end.sort_by(&:distance)
    end

    def find(line, token_id)
      call(line).find { |target| target.token.id == token_id.to_i }
    end

    private

    def creatures
      @attacker.game_map.board_tokens.includes(:character).where(hidden: false).where.not(id: @attacker.id)
               .select { |token| creature?(token) }
    end

    def creature?(token)
      !token.character.pc? && !token.character.companion? && token.hit_points.present?
    end

    def distance_to(token)
      shorter, longer = [(token.column - @attacker.column).abs, (token.row - @attacker.row).abs].minmax
      (longer + (shorter / 2)) * @cell_length
    end
  end
end
