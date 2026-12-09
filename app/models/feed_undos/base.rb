module FeedUndos
  # What every undo from the feed shares: the line keeps what to put back and is struck through. Under the lock of
  # the turn by turn, then of the tokens and of the line: two clicks never give back twice
  class Base
    # What came back, for the pages that show it: the fighter whose action of the turn came back, the token whose hit
    # points came back, the character whose values or bag changed, the other lines undone with it, the characters whose
    # healing was taken back
    Result = Data.define(:fighter, :target, :character, :lines, :healed) do
      def initialize(fighter: nil, target: nil, character: nil, lines: [], healed: []) = super
    end

    # A line written before it kept the action of the turn it spent is never offered
    def self.undoable?(params) = params.key?("turn_action")

    # The label of the action of the turn the line spent, in the words of the template (« Action bonus »)
    def self.turn_action_label(line)
      key = line.event_params["turn_action"]
      line.game_table.turn_actions.find { |action| action["key"] == key }&.dig("label") || key
    end

    def initialize(line)
      @line = line
      @params = line.event_params
    end

    def call
      ActiveRecord::Base.transaction do
        TurnByTurn.lock.find_by(game_table_id: @line.game_table_id)
        put_back
      end
    end

    private

    # What a spell or a potion gave back (TurnSpells::Healing), taken back with the death saving throws it cleared; the
    # characters it lowered.
    # already_locked: the character the undo holds, never locked twice
    def take_back_the_healed(already_locked)
      Array(@params["healed"]).sort_by { |healed| healed["character_id"].to_i }.filter_map do |healed|
        id = healed["character_id"]
        target = id == already_locked&.id ? already_locked : healed_character(id)
        next unless target

        lower_the_hit_points(target, healed["hit_points_healed"].to_i)
        target.put_back_death_saves(healed["death_saves"])
        target.save!
        target
      end
    end

    def healed_character(character_id)
      Character.lock.find_by(id: character_id, game_table_id: @line.game_table_id)
    end

    # Neither from the temporary ones nor counted as a hit at 0
    def lower_the_hit_points(character, amount)
      points = character.hit_points
      return unless points && amount.positive?

      current = (points["current"] - amount).clamp(0, points["max"])
      key = character.hit_points_field["key"]
      character.sheet = character.sheet.to_h.merge(key => points.merge("current" => current))
    end

    def locked_token(param)
      BoardToken.lock.find_by(id: @params[param])
    end

    def undo_the_line
      @line.lock!
      raise Refused if @line.undone?

      @line.update!(undone_at: Time.current)
    end

    # Whether it came back: false once its turn is over, or for a token removed since
    def give_back_the_action(token)
      key = @params["turn_action"]
      return false unless token && key && token.turn_actions_spent.include?(key)

      token.update!(turn_actions_spent: token.turn_actions_spent_but_one(key))
    end
  end
end
