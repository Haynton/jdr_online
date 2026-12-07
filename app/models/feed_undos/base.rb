module FeedUndos
  # What every undo of a choice made on a turn shares (decisions of Anthony, 4 December): the line keeps what to put
  # back (its event_params: the action of the turn it spent, the token that spent it), the line is struck through, and
  # the action of the turn comes back if it is still spent (a turn gone by has already given it back). Under the lock
  # of the turn by turn, then of the tokens, then of the line, then of what it put back: two clicks at once never give
  # back twice. Each kind of line says what else it puts back (put_back), the question asked before (question, its
  # texts under SCOPE: question, confirm, keep). Raises Refused for a line already undone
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

    # What a spell or a potion gave back (TurnSpells::Healing), taken back; the characters it lowered.
    # already_locked: the character the undo holds, never locked twice
    def take_back_the_healed(already_locked)
      Array(@params["healed"]).sort_by { |healed| healed["character_id"].to_i }.filter_map do |healed|
        id = healed["character_id"]
        target = id == already_locked&.id ? already_locked : healed_character(id)
        next unless target

        lower_the_hit_points(target, healed["hit_points_healed"].to_i)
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
      return false unless token && key && token.turn_action_spent?(key)

      token.update!(turn_actions_spent: token.turn_actions_spent - [key])
    end
  end
end
