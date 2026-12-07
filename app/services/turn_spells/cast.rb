module TurnSpells
  # « Lancer » a spell from the window « Sorts » of the card of the turn (decisions of Anthony, 4 December): a spell
  # of the character, whose casting time spends an action of the turn (SpellCasting); a spell of level 1 or more spends
  # the slot the player chose (its level or higher, from a pool that has one left); a spell that needs concentration
  # ends the one held, and is held in its place. Written in the feed (« Elowen lance Projectile magique (niveau 2) »);
  # the game master applies the rest. Under the lock of the turn by turn, then of the token, then of the character:
  # two clicks at once never spend one slot twice. Raises Refused when it may not be cast.
  # Out of its turn, in answer to a creature that hit the character (reaction_to: the line of the hit, ReactionOffers):
  # a spell whose casting time spends an action out of the turn (« Réaction »), while the line still waits. Out of
  # its turn too, from the window « Réaction » of the card of the player (out_of_turn: true, decision of Anthony,
  # 5 December): such a spell, cast before anyone hits (« Contresort »). A spell that heals gives back its hit points to
  # the characters of the table chosen that fight on the board (healing, Healing)
  class Cast
    include Spending

    class Refused < StandardError; end

    def initialize(token, spell_key, slot = nil, reaction_to: nil, out_of_turn: false)
      @token = token
      @target_ids = []
      @random = Random.new
      @spell_key = spell_key.to_s
      @slot = slot.to_s
      @reaction_to = reaction_to
      @out_of_turn = out_of_turn || reaction_to.present?
      @character = token.character
      @game_table = @character.game_table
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
        lock_the_turn
        spell = @character.spells.to_a.find { |known| known["key"] == @spell_key } or raise Refused
        spend(turn_action_of(spell))
        slot_level = spend_a_slot(spell)
        ended = hold_concentration(spell)
        healed = heal(spell, slot_level || spell["level"], targets(spell))
        @character.save!
        record(spell, slot_level, ended, healed)
      end
    end

    private

    # The characters chosen that have a token on the board; one out of the range of the spell is refused (Reach)
    def targets(spell)
      board = @game_table.board_game_map
      return [] if @target_ids.empty? || board.nil?

      tokens = board.board_tokens.includes(:character).where(character_id: characters_of_the_players_chosen).to_a
      reach = Reach.new(@token, spell)
      raise Refused unless tokens.all? { |token| reach.reaches?(token) }

      tokens.map(&:character).uniq
    end

    def lock_the_turn
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @token.lock!
      @character.lock!
      raise Refused unless turn_by_turn&.running?
      return answer_the_hit if @reaction_to

      raise Refused unless (turn_by_turn.current_board_token_id == @token.id) != @out_of_turn
    end

    def answer_the_hit
      aimed_at_it = @reaction_to.event_params["target_token_id"] == @token.id
      raise Refused unless aimed_at_it && ReactionOffers.close(@reaction_to, ReactionOffers::CAST)
    end

    def turn_action_of(spell)
      @out_of_turn ? @spell_casting.out_of_turn_action_of(spell) : @spell_casting.turn_action_of(spell)
    end

    def spend(key)
      raise Refused if key.nil? || @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    def record(spell, slot_level, ended, healed)
      fighter = @token.displayed_name
      ended_line = record_cast("concentration_ended", fighter:, spell: ended) if ended
      details = undo_details(spell, ended, ended_line).merge(healed)
      return record_cast("spell_cast", fighter:, spell: spell["name"], **details) unless slot_level

      record_cast("spell_cast_with_slot", fighter:, spell: spell["name"], level: slot_level, slot: @slot, **details)
    end

    # What the game master needs to undo it from the feed (FeedUndos::SpellCast): the concentration it ended comes back
    def undo_details(spell, ended, ended_line)
      { turn_action: turn_action_of(spell), concentration: @spell_casting.concentration?(spell),
        ended_concentration: ended, ended_line_id: ended_line&.id }.compact
    end

    def record_cast(event_key, **params)
      ChatMessage.record_event(@game_table, event_key, **params, fighter_token_id: @token.id)
    end
  end
end
