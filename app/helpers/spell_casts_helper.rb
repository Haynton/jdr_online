# The spells of a player in the game room (decisions of 4 December): what « Sorts » offers on the card of their turn
# and in the deck of their spells (game_rooms/_spell_deck, SpellDecksHelper), the spells grouped as in the panel
# « Sorts » (summary_spell_groups), why one cannot be cast on the turn, and the slots left by level
module SpellCastsHelper
  # A level of slots of a pool: its key in the spent slots (« 2 », « Occultiste:2 »), its level, how many are left
  # and how many it has, the name of its pool when the character has more than one (the pact slots), else nil
  SlotOption = Data.define(:value, :level, :left, :count, :pool)

  # The button « Sorts » of the card of the turn: a player's character with spells, of a template that says how
  # they are cast
  def spell_casts_offered?(token)
    character = token.character
    character.pc? && character.game_table.spell_casting.offered? && character.spells.to_a.any?
  end

  # Every action of the turn it would spend is used: the button stays, greyed, saying why
  def spell_casts_spent?(token)
    token.character.game_table.spell_casting.turn_actions.all? { |key| token.turn_action_spent?(key) }
  end

  # The groups of the panel « Sorts », without the spells of a spellbook that are not prepared
  def castable_spell_groups(character)
    prepared = character.spells.to_a.pluck("key")
    summary_spell_groups(character).filter_map do |title, spells|
      castable = spells.select { |spell| prepared.include?(spell["key"]) }
      [title, castable] if castable.any?
    end
  end

  # Why a spell cannot be cast on the turn now, nil when it can
  def spell_cast_refusal(token, spell)
    turn_action = token.character.game_table.spell_casting.turn_action_of(spell)
    return t("game_rooms.spell_deck.not_on_a_turn") unless turn_action

    t("game_rooms.spell_deck.spent") if token.turn_action_spent?(turn_action)
  end

  # Every level of slot of every pool (the pact slots beside the others), with how many are left
  def spell_slot_options(character)
    pools = character.spell_slot_pools
    pools.flat_map do |slots|
      slots.counts.map do |level, count|
        SlotOption.new(slots.used_key(level), level, count - slots.used_at(level), count,
                       (slots.label if pools.many?))
      end
    end
  end
end
