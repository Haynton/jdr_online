# The window « Sorts » of the card of a player's turn (game_tables/board_tokens/spell_casts/new, decisions of
# 4 December): the spells of the character grouped as in the panel « Sorts » (summary_spell_groups), each with the
# action of the turn its casting time spends in a pill (SpellCasting), or its casting time, greyed, when it is not cast
# on a turn (« Réaction », « 1 minute »); then the slots left to cast one of level 1 or more
module SpellCastsHelper
  FRAME = "turn-spell-casts".freeze
  # A slot to choose: its key in the spent slots (« 2 », « Occultiste:2 »), its level, how many are left, its words
  SlotOption = Data.define(:value, :level, :left, :label)
  SLOT_TILE_CLASSES = "flex items-center #{GeneralActionsHelper::TILE_STATE_CLASSES} py-1.5".freeze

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

  # [value, label] of the pills that filter the spells of the window by casting time (SpellCasting#filters_for)
  def spell_cast_filters(character)
    spells = castable_spell_groups(character).flat_map { |_title, group_spells| group_spells }
    character.game_table.spell_casting.filters_for(spells)
  end

  # Why a spell cannot be cast now, nil when it can
  def spell_cast_refusal(token, spell)
    turn_action = token.character.game_table.spell_casting.turn_action_of(spell)
    return t("game_tables.board_tokens.spell_casts.new.not_on_a_turn") unless turn_action

    t("game_tables.board_tokens.spell_casts.new.spent") if token.turn_action_spent?(turn_action)
  end

  # Every level of slot of every pool (the pact slots beside the others), with how many are left
  def spell_slot_options(character)
    pools = character.spell_slot_pools
    pools.flat_map do |slots|
      slots.counts.map do |level, count|
        left = count - slots.used_at(level)
        label = t("game_tables.board_tokens.spell_casts.new.slot", level:, count: left)
        SlotOption.new(slots.used_key(level), level, left, pools.many? ? "#{slots.label} · #{label}" : label)
      end
    end
  end
end
