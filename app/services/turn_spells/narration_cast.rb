module TurnSpells
  # « Utiliser » a spell from the deck of the card of a player out of a fight (decision of Anthony, 4 December: like
  # the window « Sorts » of the turn): no action of a turn to spend, only the slot chosen and the concentration, and a
  # line in the feed (« Elowen lance Soins (niveau 1) ») that the game master may undo (FeedUndos::SpellCast, by its
  # character_id). Refused while a turn by turn runs: the spells are then cast on the turn. Under the lock of the turn
  # by turn, then of the character. A spell that heals gives back its hit points to the characters of the table chosen
  # (healing, Healing). Raises Cast::Refused when it may not be cast
  class NarrationCast
    include Spending

    def initialize(character, spell_key, slot = nil)
      @character = character
      @target_ids = []
      @random = Random.new
      @spell_key = spell_key.to_s
      @slot = slot.to_s
      @game_table = character.game_table
      @spell_casting = @game_table.spell_casting
    end

    # The characters a spell that heals is cast on (Healing), and the dice it rolls
    def healing(target_ids, random: Random.new)
      @target_ids = Array(target_ids)
      @random = random
      self
    end

    def call
      ActiveRecord::Base.transaction do
        lock_the_narration
        spell = @character.spells.to_a.find { |known| known["key"] == @spell_key } or raise Cast::Refused
        slot_level = spend_a_slot(spell)
        ended = hold_concentration(spell)
        healed = heal(spell, slot_level || spell["level"], @game_table.characters.where(id: @target_ids).to_a)
        @character.save!
        record(spell, slot_level, ended, healed)
      end
    end

    private

    def lock_the_narration
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @character.lock!
      raise Cast::Refused if turn_by_turn&.running?
    end

    def record(spell, slot_level, ended, healed)
      fighter = @character.name
      ended_line = record_cast("concentration_ended", fighter:, spell: ended) if ended
      details = { concentration: @spell_casting.concentration?(spell), ended_concentration: ended,
                  ended_line_id: ended_line&.id }.compact.merge(healed)
      return record_cast("spell_cast", fighter:, spell: spell["name"], **details) unless slot_level

      record_cast("spell_cast_with_slot", fighter:, spell: spell["name"], level: slot_level, slot: @slot, **details)
    end

    def record_cast(event_key, **params)
      ChatMessage.record_event(@game_table, event_key, **params, character_id: @character.id)
    end
  end
end
