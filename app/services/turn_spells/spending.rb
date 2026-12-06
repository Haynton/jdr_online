module TurnSpells
  # What casting a spell spends of the character, on a turn (TurnSpells::Cast) or out of a fight
  # (TurnSpells::NarrationCast): the slot the player chose, and the concentration. Reads @character, @slot and
  # @spell_casting; raises Cast::Refused for a slot that cannot pay the spell
  module Spending
    private

    # The slot chosen, written as its key in the spent slots (« 2 », or « Occultiste:2 » for a pool of its own)
    def spend_a_slot(spell)
      spell_level = spell["level"].to_i
      return if spell_level.zero?

      pool, _, level = @slot.rpartition(":")
      slot_level = level.to_i
      refused = slot_level < spell_level || @character.change_spell_slot(slot_level, 1, pool: pool.presence)
      raise Cast::Refused if refused

      slot_level
    end

    # The name of the spell it ends, if any
    def hold_concentration(spell)
      return unless @spell_casting.concentration?(spell)

      ended = @character.concentration_spell
      @character.concentration_spell = spell["name"]
      ended
    end
  end
end
