module ReactionTriggers
  # A creature casts a spell within the range of the reaction (Counterspell), told by the game master
  class SpellCast < Base
    KEY = "spell_cast".freeze
    EVENT_KEY = "creature_spell_announced".freeze
  end
end
