module TurnAttacks
  # An attack of a creature on a character of the players told to the whole table, without its dice (decisions of
  # Anthony, 9 December: Grom lost 38 PV and his player read nothing; « pas d'info sur les dés pour le joueur »): its
  # miss, or its hit with the hit points lost once its damage is dealt, the rolls themselves staying with the game
  # master. The one that answered a character leaving its reach (ReactionOffers::CreatureReachLeft) says it was an
  # attack of opportunity, once (told). Struck through with the damage it tells (told_line_id,
  # FeedUndos::CreatureDamage#told_line)
  class CreatureAttackTold
    STRUCK = "told_creature_hit".freeze
    MISSED = "told_creature_miss".freeze
    OPPORTUNITY_STRUCK = "told_opportunity_hit".freeze
    OPPORTUNITY_MISSED = "told_opportunity_miss".freeze
    # The line of the game master each one follows, and the line told for a normal attack and for an opportunity
    TOLD_BY = { "creature_damage_dealt" => [STRUCK, OPPORTUNITY_STRUCK],
                "creature_attack_missed" => [MISSED, OPPORTUNITY_MISSED] }.freeze
    STRUCK_KEYS = [STRUCK, OPPORTUNITY_STRUCK].freeze

    def initialize(token, chat_message)
      @token = token
      @chat_message = chat_message
    end

    def call
      keys = TOLD_BY[@chat_message.event_key]
      return unless keys

      ActiveRecord::Base.transaction do
        reaction = reaction_answered
        reaction&.update!(event_params: reaction.event_params.merge("told" => true))
        ChatMessage.record_event(@token.character.game_table, reaction ? keys.last : keys.first, **told_params)
      end
    end

    private

    def reaction_answered
      ReactionOffers.creature_lines_of_the_turn(@token.character.game_table)
                    .where("event_params->>'reaction' = ?", ReactionOffers::CAST)
                    .where("event_params->>'creature_token_id' = ?", @token.id.to_s)
                    .where("event_params->>'target_token_id' = ?", @chat_message.event_params["target_token_id"].to_s)
                    .where.not("event_params ? 'told'").lock.last
    end

    def told_params
      @chat_message.event_params.slice("creature", "attack", "target", "target_token_id", "damage", "critical")
                   .symbolize_keys.merge(told_line_id: @chat_message.id)
    end
  end
end
