module ReactionTriggers
  # A creature deals damage to the character (Hellish Rebuke)
  class Damage < Base
    KEY = "damage".freeze
    EVENT_KEY = "creature_damage_dealt".freeze
  end
end
