module ReactionOffers
  # The spells a character may cast out of its turn now (decisions of Anthony, 4 December): those whose casting time
  # the template spends out of the turn (SpellCasting#out_of_turn_action_of: « Réaction »), while that action of the
  # turn is still there, each with the lowest slot left that casts it (none for a cantrip). A spell without a slot left
  # is left out. Only a player's character casts. trigger: only the spells that answer it (ReactionTriggers, read in the
  # template: SpellCasting#reaction_trigger_of); without, all of them (the window « Réaction » of the card). A creature
  # leaving the reach is also answered by an attack of opportunity with a melee weapon (opportunity_lines)
  class Choices
    # slot: its key in the spent slots (« 1 », « Occultiste:1 »), nil for a cantrip
    Choice = Data.define(:spell, :turn_action, :slot, :slot_level)

    def initialize(token, trigger: nil)
      @token = token
      @trigger = trigger
      @character = token.character
      @spell_casting = @character.game_table.spell_casting
    end

    def call
      return [] unless @character.pc?

      @character.spells.to_a.filter_map { |spell| choice_for(spell) }
    end

    # [its line, its place in the list of the weapons], while the action of the turn it spends is left
    def opportunity_lines
      turn_action = @character.game_table.weapon_attack_rules["opportunity_turn_action"]
      return [] unless @trigger == ReactionTriggers::LeavesReach::KEY && @character.pc? && turn_action
      return [] if @token.turn_action_spent?(turn_action)

      TurnAttacks.opportunity_lines(@character)
    end

    def any? = call.any? || opportunity_lines.any?

    private

    def choice_for(spell)
      turn_action = @spell_casting.out_of_turn_action_of(spell)
      return if turn_action.nil? || @token.turn_action_spent?(turn_action) || !answers_the_trigger?(spell)

      level = spell["level"].to_i
      return Choice.new(spell:, turn_action:, slot: nil, slot_level: nil) if level.zero?

      slot, slot_level = lowest_slot_from(level)
      Choice.new(spell:, turn_action:, slot:, slot_level:) if slot
    end

    def answers_the_trigger?(spell)
      @trigger.nil? || @spell_casting.reaction_trigger_of(spell) == @trigger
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
