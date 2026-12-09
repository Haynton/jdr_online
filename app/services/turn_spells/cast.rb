module TurnSpells
  # A spell cast on a turn, or out of it as a reaction: spends its action, its slot and the concentration, heals its
  # targets. Under the lock of the turn by turn, then of the token and the character: a slot is never spent twice
  class Cast
    include Spending

    # Why it was refused, as the card of the spell says it (SpellDecksHelper::REFUSED_MESSAGES)
    class Refused < StandardError
      def reason = :refused
    end

    # A spell that heals sent without a target
    class NoTarget < Refused
      def reason = :no_target
    end

    # A spell that heals sent on dead characters alone
    class DeadTargets < Refused
      def reason = :dead_targets
    end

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
        spell = known_spell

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
      return answer_the_line if @reaction_to

      raise Refused unless (turn_by_turn.current_board_token_id == @token.id) != @out_of_turn
    end

    def answer_the_line
      aimed_at_it = @reaction_to.event_params["target_token_id"] == @token.id
      raise Refused unless aimed_at_it && ReactionOffers.close(@reaction_to, ReactionOffers::CAST)
    end

    # In answer to a line, only a spell the template says answers its trigger (Bouclier to a hit)
    # One the character knows, and that answers the trigger of the line it answers
    def known_spell
      spell = @character.spells.to_a.find { |known| known["key"] == @spell_key } or raise Refused
      raise Refused unless answers_the_reaction?(spell)

      spell
    end

    def answers_the_reaction?(spell)
      @reaction_to.nil? || @spell_casting.reaction_trigger_of(spell) == ReactionOffers.trigger_of(@reaction_to)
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

    # Its round: the window « Demander un jet » of the game master offers the DC of a spell cast on this turn
    # (RollRequests::SpellJustCast)
    def record_cast(event_key, **params)
      ChatMessage.record_event(@game_table, event_key, **params, fighter_token_id: @token.id,
                                                                 round: @game_table.turn_by_turn&.round)
    end
  end
end
