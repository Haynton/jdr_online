module TurnSpells
  # « Lancer » a spell from the window « Sorts » of the card of the turn (decisions of Anthony, 4 December): a spell
  # of the character, whose casting time spends an action of the turn (SpellCasting); a spell of level 1 or more spends
  # the slot the player chose (its level or higher, from a pool that has one left); a spell that needs concentration
  # ends the one held, and is held in its place. Written in the feed (« Elowen lance Projectile magique (niveau 2) »);
  # the game master applies the rest. Under the lock of the turn by turn, then of the token, then of the character:
  # two clicks at once never spend one slot twice. Raises Refused when it may not be cast.
  # Out of its turn, in answer to a creature that hit the character (reaction_to: the line of the hit, ReactionOffers):
  # a spell whose casting time spends an action out of the turn (« Réaction »), while the line still waits
  class Cast
    class Refused < StandardError; end

    def initialize(token, spell_key, slot = nil, reaction_to: nil)
      @token = token
      @spell_key = spell_key.to_s
      @slot = slot.to_s
      @reaction_to = reaction_to
      @character = token.character
      @game_table = @character.game_table
      @spell_casting = @game_table.spell_casting
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_turn
        spell = @character.spells.to_a.find { |known| known["key"] == @spell_key } or raise Refused
        spend(turn_action_of(spell))
        slot_level = spend_a_slot(spell)
        ended = hold_concentration(spell)
        @character.save!
        record(spell, slot_level, ended)
      end
    end

    private

    def lock_the_turn
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @token.lock!
      @character.lock!
      raise Refused unless turn_by_turn&.running?
      return answer_the_hit if @reaction_to

      raise Refused unless turn_by_turn.current_board_token_id == @token.id
    end

    def answer_the_hit
      aimed_at_it = @reaction_to.event_params["target_token_id"] == @token.id
      raise Refused unless aimed_at_it && ReactionOffers.close(@reaction_to, ReactionOffers::CAST)
    end

    def turn_action_of(spell)
      @reaction_to ? @spell_casting.out_of_turn_action_of(spell) : @spell_casting.turn_action_of(spell)
    end

    def spend(key)
      raise Refused if key.nil? || @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    # The slot chosen, written as its key in the spent slots (« 2 », or « Occultiste:2 » for a pool of its own)
    def spend_a_slot(spell)
      spell_level = spell["level"].to_i
      return if spell_level.zero?

      pool, _, level = @slot.rpartition(":")
      slot_level = level.to_i
      raise Refused if slot_level < spell_level || @character.change_spell_slot(slot_level, 1, pool: pool.presence)

      slot_level
    end

    # The name of the spell it ends, if any
    def hold_concentration(spell)
      return unless @spell_casting.concentration?(spell)

      ended = @character.concentration_spell
      @character.concentration_spell = spell["name"]
      ended
    end

    def record(spell, slot_level, ended)
      fighter = @token.displayed_name
      ended_line = record_cast("concentration_ended", fighter:, spell: ended) if ended
      details = undo_details(spell, ended, ended_line)
      return record_cast("spell_cast", fighter:, spell: spell["name"], **details) unless slot_level

      record_cast("spell_cast_with_slot", fighter:, spell: spell["name"], level: slot_level, slot: @slot, **details)
    end

    # What the game master needs to undo it from the feed (FeedUndos::SpellCast): the concentration it ended comes back
    def undo_details(spell, ended, ended_line)
      { turn_action: turn_action_of(spell), concentration: @spell_casting.concentration?(spell),
        ended_concentration: ended, ended_line_id: ended_line&.id }.compact
    end

    def record_cast(event_key, **params)
      ChatMessage.record_event(@game_table, event_key, **params, fighter_token_id: @token.id)
    end
  end
end
