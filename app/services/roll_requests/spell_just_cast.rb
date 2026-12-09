module RollRequests
  # The player's character whose turn it is, when it cast a spell on this turn (TurnSpells::Cast): the window
  # « Demander un jet » of the game master opens on the DC of its spells, nobody chosen yet, for the creatures its
  # spell touches (decision of Anthony, 9 December: « Boule de feu » asked the save of Ilvara herself)
  class SpellJustCast
    def initialize(game_table)
      @turn_by_turn = game_table.turn_by_turn
    end

    # Whether a difficulty offered (Difficulties::Offer) is the DC of its spells: of its fields placed roll_difficulty,
    # the one shown with its spells (spell_stat), else the first
    def offer?(offer)
      caster = self.caster
      return false unless caster && offer.name == caster.name

      fields = GameRoomPlaces.fields(caster.sheet_fields, "roll_difficulty")
      spell_dc = GameRoomPlaces.field(fields, "spell_stat") || fields.first
      offer.label == spell_dc&.dig("label")
    end

    def caster
      return @caster if defined?(@caster)

      token = @turn_by_turn&.current_board_token
      @caster = (token.character if token&.character&.pc? && cast_on_this_turn?(token))
    end

    private

    def cast_on_this_turn?(token)
      ChatMessage.where(game_table_id: @turn_by_turn.game_table_id, event_key: FeedUndos::SpellCast::EVENT_KEYS,
                        undone_at: nil)
                 .where("event_params->>'fighter_token_id' = ?", token.id.to_s)
                 .exists?(["event_params->>'round' = ?", @turn_by_turn.round.to_s])
    end
  end
end
