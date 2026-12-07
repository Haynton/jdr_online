module TurnSpells
  # Whether a spell cast on a turn reaches a token (decision of Anthony, 7 December): its range in the unit of the grid
  # (SpellCasting#range_of: 1,5 m for a touch, 0 for oneself), measured from its caster like a weapon
  # (TurnAttacks::GridDistance). Its caster is always reached; a spell without a range reaches anyone
  class Reach
    def initialize(caster_token, spell)
      @caster_token = caster_token
      game_table = caster_token.character.game_table
      @range = game_table.spell_casting.range_of(spell)
      @cell_length = game_table.grid["cell_length"]
    end

    def reaches?(token)
      return true if @range.nil? || token.id == @caster_token.id

      TurnAttacks::GridDistance.between(@caster_token, token, @cell_length) <= @range
    end
  end
end
