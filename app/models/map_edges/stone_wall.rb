module MapEdges
  # A wall of stones
  class StoneWall < MapEdges::Base
    KEY = "stone_wall".freeze

    def blocks_tokens?
      true
    end
  end
end
