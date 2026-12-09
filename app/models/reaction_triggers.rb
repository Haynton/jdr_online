# The registry of what makes a fighter react out of its turn (decision of Anthony, 9 December: « Réagir » only on a
# real trigger, detected by the server): hit by an attack, damage taken, a creature leaving its reach, a spell cast
# in range, a fall. A template says which of its spells answers which (character_fields.spell_casting.reaction_triggers,
# SpellCasting#reaction_trigger_of). A new trigger: its class in app/models/reaction_triggers, its line in ALL
module ReactionTriggers
  ALL = [ReactionTriggers::Hit, ReactionTriggers::Damage, ReactionTriggers::LeavesReach, ReactionTriggers::SpellCast,
         ReactionTriggers::Fall].freeze

  def self.all
    @all ||= ALL.map(&:new)
  end

  def self.keys
    all.map(&:key)
  end

  def self.find(key)
    all.find { |trigger| trigger.key == key }
  end

  # The trigger a line of the feed raises, nil for the others
  def self.raised_by(line)
    all.find { |trigger| trigger.event_key == line.event_key && trigger.offered_on?(line) }
  end

  def self.event_keys
    all.map(&:event_key)
  end
end
