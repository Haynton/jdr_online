module SheetTemplates
  # What a reaction spell answers (character_fields.spell_casting.reaction_triggers, decision of Anthony, 9 December):
  # the list field of the spells that says it (trigger_from), and for each of its options the trigger the server
  # detects (triggers: [{ option, trigger }], a key of ReactionTriggers). Read by SpellCasting#reaction_trigger_of
  class SpellReactionTriggersCheck < Check
    def call
      spell_casting = @sheet_template.character_fields.to_h["spell_casting"]
      settings = spell_casting["reaction_triggers"] if spell_casting.is_a?(Hash)
      return [] if settings.nil? || valid?(settings)

      [[:invalid_spell_reaction_triggers, { triggers: ReactionTriggers.keys.join(", ") }]]
    end

    private

    # Each option of the field gets one trigger
    def valid?(settings)
      return false unless settings.is_a?(Hash) && settings.keys.sort == %w[trigger_from triggers]

      triggers = settings["triggers"]
      triggers.is_a?(Array) && triggers.all? { |trigger| valid_trigger?(trigger) } &&
        triggers.pluck("option").sort == options_of(settings["trigger_from"])&.sort
    end

    # The options of the list field of the spells it names; nil for any other field
    def options_of(key)
      field = fields_of("spell_fields").find { |spell_field| spell_field["key"] == key }
      field["options"].to_a if field&.dig("type") == "choice"
    end

    def valid_trigger?(trigger)
      trigger.is_a?(Hash) && trigger.keys.sort == %w[option trigger] &&
        ReactionTriggers.keys.include?(trigger["trigger"])
    end
  end
end
