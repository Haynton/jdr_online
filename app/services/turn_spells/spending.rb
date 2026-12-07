module TurnSpells
  # What casting a spell spends of the character, on a turn (Cast) or out of a fight (NarrationCast): the slot chosen,
  # the concentration, and the hit points it gives back to its targets (Healing)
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

    # What it gave back to its targets, kept on its line ({} when it healed none). The caster among them is its own
    # object, already locked and saved with the slot
    def heal(spell, slot_level, targets)
      targets = targets.sort_by(&:id).map { |target| target.id == @character.id ? @character : target.lock! }
      healed = Healing.new(@character, spell, slot_level, targets, random: @random).call
      healed.any? ? { healed: } : {}
    end

    # The characters of the players chosen, as the deck offers them (SpellDecksHelper): an NPC or an enemy sent in their
    # place is refused, its name and hit points would reach the whole table
    def characters_of_the_players_chosen
      ids = @target_ids.map(&:to_i).uniq
      chosen = @game_table.characters.pc.complete.where(id: ids)
      raise Cast::Refused unless chosen.size == ids.size

      chosen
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
