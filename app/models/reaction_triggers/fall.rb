module ReactionTriggers
  # A creature falls within the range of the reaction (Feather Fall), from a map event set as a fall
  class Fall < Base
    KEY = "fall".freeze
    EVENT_KEY = "fall_announced".freeze
  end
end
