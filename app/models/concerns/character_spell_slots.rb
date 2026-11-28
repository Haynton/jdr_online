# The spell slots a player's character spends in the game room (decision of 26 November: saved, by its player or the
# game master, a line in the chat of the game master only), by level of spell in spell_slots_used. A long rest gives
# them all back; a short rest those of a pool whose slots come back then (CharacterSheets::SpellSlots#short_rest: the
# pact slots, declared by the template). With multiclassing, a class that keeps its slots apart (the warlock) has its
# own pool beside the shared one (CharacterSheets::SpellSlots#pools)
module CharacterSpellSlots
  extend ActiveSupport::Concern

  # Its first pool of slots
  def spell_slots
    spell_slot_pools.first
  end

  def spell_slot_pools
    pc? ? CharacterSheets::SpellSlots.new(self).pools : []
  end

  # amount spent when positive, given back when negative, in a pool (nil: the first one). The error, nil once changed
  # (not saved here)
  def change_spell_slot(spell_level, amount, pool: nil)
    slots = CharacterSheets::SpellSlots.new(self).find(pool) if pc?
    return :no_slot unless slots&.total(spell_level)&.positive?

    used = slots.used_at(spell_level) + amount
    return :not_enough if used > slots.total(spell_level)
    return :nothing_spent if used.negative?

    self.spell_slots_used = spell_slots_used.to_h.merge(slots.used_key(spell_level) => used)
    nil
  end

  # A short rest gives back only the pools that come back then
  def give_back_spell_slots(short_rest: false)
    return self.spell_slots_used = {} unless short_rest

    spell_slot_pools.select(&:short_rest).each do |slots|
      self.spell_slots_used = spell_slots_used.to_h.except(*slots.counts.map { |level, _count| slots.used_key(level) })
    end
  end
end
