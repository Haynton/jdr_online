module FeedUndos
  # The damage of a creature undone by the game master (TurnAttacks::DamageTaken, decision of Anthony, 5 December): its
  # target gets back the hit points and the temporary hit points it really lost (kept on the line). Nothing of the turn
  # to give back: the attack spent its action with « Toucher ». A target removed since is left out; the line the table
  # read for it struck through too
  class CreatureDamage < Base
    EVENT_KEYS = [DiceRolls::CreatureAttackRecorder::DAMAGE_EVENT_KEYS[:dealt],
                  *RollRequests::SaveDamage::DEALT_KEYS.values].freeze
    SCOPE = "game_rooms.chat.undo.creature_damage".freeze

    # Every line of a damage dealt keeps what it took
    def self.undoable?(params) = params.key?("hit_points_taken")

    def self.question(line)
      params = line.event_params
      key = params["temporary_hit_points_taken"].to_i.positive? ? "temporary" : "question"
      ["#{SCOPE}.#{key}", { creature: params["creature"] || params["damage_text"],
                            **params.slice("target", "hit_points_taken", "temporary_hit_points_taken").symbolize_keys }]
    end

    private

    def put_back
      target = locked_token("target_token_id")
      undo_the_line
      lines = [told_line].compact
      return Result.new(lines:) unless target

      character = target.character
      character.lock!
      give_back(target)
      character.save!
      character.pc? ? Result.new(character:, lines:) : Result.new(target:, lines:)
    end

    # The line the table read for it (TurnAttacks::CreatureAttackTold), struck through with it
    def told_line
      line = @line.game_table.chat_messages.where(event_key: TurnAttacks::CreatureAttackTold::STRUCK_KEYS)
                  .find_by("event_params->>'told_line_id' = ?", @line.id.to_s)
      line&.tap { |told| told.update!(undone_at: Time.current) }
    end

    def give_back(target)
      character = target.character
      holder = character.pc? ? character : target
      holder.change_hit_points(@params["hit_points_taken"].to_i)
      holder.change_temporary_hit_points(@params["temporary_hit_points_taken"].to_i)
    end
  end
end
