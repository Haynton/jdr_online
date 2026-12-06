module MapEdges
  # What every edge shares: its key, the word the layout stores for the side between two cells
  class Base
    def key
      self.class::KEY
    end

    # Whether no token crosses it (MapPassage#blocked_sides); twin: blocksTokens of its JavaScript module
    def blocks_tokens?
      false
    end
  end
end
