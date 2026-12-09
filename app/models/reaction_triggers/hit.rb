module ReactionTriggers
  # An attack roll hits the character (Shield)
  class Hit < Base
    KEY = "hit".freeze
    EVENT_KEY = "creature_attack_hit".freeze

    # No reaction makes a critical hit miss
    def offered_on?(line) = !line.event_params["critical"]
  end
end
