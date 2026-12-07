module FeedUndos
  # A spell cast on a turn, undone by the game master (TurnSpells::Cast, decisions of Anthony, 4 December: everything
  # back as before): the action of the turn, the slot spent, and the concentration it ended, held again while this
  # spell is still held (or nothing is), its line « cesse de se concentrer » struck through with it. A spell used out of
  # a fight (TurnSpells::NarrationCast) spent no action of a turn: its line keeps its character instead, and its
  # question says nothing of an action (its texts under narration_…). The hit points it gave back are taken back
  class SpellCast < Base
    EVENT_KEYS = %w[spell_cast spell_cast_with_slot].freeze
    SCOPE = "game_rooms.chat.undo.spell_cast".freeze

    def self.undoable?(params) = super || params.key?("character_id")

    def self.question(line)
      params = line.event_params
      parts = [("narration" unless params["turn_action"]), ("slot" if params["slot"]),
               ("concentration" if params["ended_concentration"])].compact
      ["#{SCOPE}.#{parts.join('_').presence || 'question'}",
       { fighter: params["fighter"], spell: params["spell"], turn_action: turn_action_label(line),
         level: params["level"], ended: params["ended_concentration"] }]
    end

    private

    def put_back
      fighter = locked_token("fighter_token_id")
      character = (fighter&.character || character_of_the_line)&.lock!
      undo_the_line
      give_back_the_action(fighter)
      return Result.new(fighter:) unless character

      give_back_the_slot(character)
      ended_line = give_back_the_concentration(character)
      character.save!
      healed = take_back_the_healed(character)
      Result.new(fighter:, character:, lines: [ended_line].compact, healed:)
    end

    # Out of a fight, the character that used the spell, among those of the table
    def character_of_the_line
      Character.find_by(id: @params["character_id"], game_table_id: @line.game_table_id)
    end

    # Its key in the spent slots (« 2 », or « Occultiste:2 » for a pool of its own); nothing when none is spent since
    def give_back_the_slot(character)
      return unless @params["slot"]

      pool, _, level = @params["slot"].rpartition(":")
      character.change_spell_slot(level.to_i, -1, pool: pool.presence)
    end

    # The line struck through with it, nil when the concentration is left as it is
    def give_back_the_concentration(character)
      return unless @params["concentration"] && [@params["spell"], nil].include?(character.concentration_spell)

      character.concentration_spell = @params["ended_concentration"]
      strike_the_ended_line
    end

    def strike_the_ended_line
      ended_line = ChatMessage.lock.find_by(id: @params["ended_line_id"], game_table_id: @line.game_table_id)
      return if ended_line.nil? || ended_line.undone?

      ended_line.update!(undone_at: Time.current)
      ended_line
    end
  end
end
