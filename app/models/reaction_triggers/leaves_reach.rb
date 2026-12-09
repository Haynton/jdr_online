module ReactionTriggers
  # A creature leaves the reach of the character's melee weapon (the attack of opportunity)
  class LeavesReach < Base
    KEY = "leaves_reach".freeze
    EVENT_KEY = "reach_left".freeze
  end
end
