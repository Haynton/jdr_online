module ReactionOffers
  # What the game master tells, or a map event, that players' characters may answer from afar (decision of Anthony,
  # 9 December): a creature casting a spell (« Lance un sort » on its card, Counterspell) or a character falling into a
  # pit (a map event set as a fall, Feather Fall). Each player's character with a spell that answers the trigger and
  # reaches the source (SpellCasting#range_of: none in numbers reaches it) gets its own line, for the game master alone,
  # and its window (Offer). A source the players do not see raises nothing
  class InRange
    def initialize(source, trigger)
      @source = source
      @trigger = ReactionTriggers.find(trigger)
      @game_table = source.character.game_table
      @spell_casting = @game_table.spell_casting
      @cell_length = @game_table.grid["cell_length"].to_d
    end

    def call
      reacting_tokens.each { |token| Offer.new(record(token)).call }
    end

    # The characters that may answer now; the source itself too (Feather Fall on the one who falls)
    def reacting_tokens
      return [] if @source.hidden? || !@game_table.turn_by_turn&.running?

      @source.game_map.board_tokens.includes(:character).select do |token|
        token.character.pc? && TurnByTurns::TurnActionsSender.player_of(token.character) && reaches?(token)
      end
    end

    private

    def reaches?(token)
      Choices.new(token, trigger: @trigger.key).call.any? do |choice|
        range = @spell_casting.range_of(choice.spell)
        range.nil? || TurnAttacks::GridDistance.between(token, @source, @cell_length) <= range
      end
    end

    def record(token)
      ChatMessage.record_event(@game_table, @trigger.event_key, game_master_only: true,
                                                                creature: @source.displayed_name,
                                                                creature_token_id: @source.id,
                                                                target: token.numbered_name, target_token_id: token.id)
    end
  end
end
