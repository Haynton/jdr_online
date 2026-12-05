module ReactionOffers
  # The spells a character may cast out of its turn now (decisions of Anthony, 4 December): those whose casting time
  # the template spends out of the turn (SpellCasting#out_of_turn_action_of: « Réaction »), while that action of the
  # turn is still there, each with the lowest slot left that casts it (none for a cantrip). A spell without a slot left
  # is left out. Only a player's character casts
  class Choices
    # slot: its key in the spent slots (« 1 », « Occultiste:1 »), nil for a cantrip
    Choice = Data.define(:spell, :turn_action, :slot, :slot_level)

    def initialize(token)
      @token = token
      @character = token.character
      @spell_casting = @character.game_table.spell_casting
    end

    def call
      return [] unless @character.pc?

      @character.spells.to_a.filter_map { |spell| choice_for(spell) }
    end

    private

    def choice_for(spell)
      turn_action = @spell_casting.out_of_turn_action_of(spell)
      return if turn_action.nil? || @token.turn_action_spent?(turn_action)

      level = spell["level"].to_i
      return Choice.new(spell:, turn_action:, slot: nil, slot_level: nil) if level.zero?

      slot, slot_level = lowest_slot_from(level)
      Choice.new(spell:, turn_action:, slot:, slot_level:) if slot
    end

    def lowest_slot_from(level)
      slots_left.select { |_slot, slot_level| slot_level >= level }.min_by(&:last)
    end

    # [its key, its level] of every slot left, of every pool
    def slots_left
      @slots_left ||= @character.spell_slot_pools.flat_map do |slots|
        slots.counts.filter_map do |slot_level, count|
          [slots.used_key(slot_level), slot_level] if count > slots.used_at(slot_level)
        end
      end
    end
  end
end
