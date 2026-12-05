module FeedUndos
  # The damage of a creature undone by the game master (TurnAttacks::DamageTaken, decision of Anthony, 5 December): its
  # target gets back the hit points and the temporary hit points it really lost (kept on the line). Nothing of the turn
  # to give back: the attack spent its action with « Toucher ». A target removed since is left out
  class CreatureDamage < Base
    EVENT_KEYS = [DiceRolls::CreatureAttackRecorder::DAMAGE_EVENT_KEYS[:dealt]].freeze
    SCOPE = "game_rooms.chat.undo.creature_damage".freeze

    # Every line of a damage dealt keeps what it took
    def self.undoable?(params) = params.key?("hit_points_taken")

    def self.question(line)
      params = line.event_params
      key = params["temporary_hit_points_taken"].to_i.positive? ? "temporary" : "question"
      ["#{SCOPE}.#{key}",
       params.slice("creature", "target", "hit_points_taken", "temporary_hit_points_taken").symbolize_keys]
    end

    private

    def put_back
      target = locked_token("target_token_id")
      undo_the_line
      return Result.new unless target

      character = target.character
      character.lock!
      give_back(target)
      character.save!
      character.pc? ? Result.new(character:) : Result.new(target:)
    end

    def give_back(target)
      character = target.character
      taken = @params["hit_points_taken"].to_i
      return target.change_hit_points(taken) unless character.pc?

      character.change_hit_points(taken)
      character.change_temporary_hit_points(@params["temporary_hit_points_taken"].to_i)
    end
  end
end
