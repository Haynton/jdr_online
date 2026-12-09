module ReactionTriggers
  # A trigger is raised by a line of the feed (EVENT_KEY): target_token_id is the character who may react,
  # creature_token_id the creature it reacts to
  class Base
    def key = self.class::KEY

    def event_key = self.class::EVENT_KEY

    def offered_on?(_line) = true
  end
end
