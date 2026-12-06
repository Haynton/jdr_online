module MapEdges
  # A wall drawn in ink
  class Wall < MapEdges::Base
    KEY = "wall".freeze

    def blocks_tokens?
      true
    end
  end
end
