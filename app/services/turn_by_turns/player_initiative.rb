module TurnByTurns
  class PlayerInitiative
    class NotAwaited < StandardError; end
    class InvalidDie < StandardError; end

    def initialize(participation, typed_die: nil, random: Random.new)
      @participation = participation
      @game_table = participation.game_table
      @rule = @game_table.dice_rolls["initiative"]
      @typed_die = typed_die
      @random = random
    end

    def sides
      @rule["sides"]
    end

    def awaited?
      token = awaited_token
      token.present? && token.initiative.nil?
    end

    def call
      token = awaited_token
      raise NotAwaited unless token

      token.with_lock do
        raise NotAwaited if token.initiative

        result = rolled_result(token.character)
        token.update_columns(initiative: result.total)
        Order.new(@game_table).place_by_roll(token)
        record(token.character, result)
      end
    end

    private

    def awaited_token
      character = @participation.character
      board_map = @game_table.board_game_map
      return unless awaiting_rolls? && character&.complete? && board_map

      board_map.board_tokens.where.not(turn_position: nil).find_by(character:)
    end

    def awaiting_rolls?
      turn_by_turn = @game_table.turn_by_turn
      turn_by_turn&.preparing? && turn_by_turn.with_initiative
    end

    def rolled_result(character)
      modifier = DiceRolls::InitiativeModifier.new(@rule).of(character)
      return DiceRolls::Roller.new(count: 1, sides:, bonus: modifier, random: @random).call unless typed?

      die = typed_die_value
      DiceRolls::Roller::Result.new(count: 1, sides:, bonus: modifier, mode_key: nil, dice: [die], kept: [die],
                                    total: die + modifier)
    end

    def typed?
      !@typed_die.nil?
    end

    def typed_die_value
      die = Integer(@typed_die.to_s, exception: false)
      raise InvalidDie unless die&.between?(1, sides)

      die
    end

    def record(character, result)
      ChatMessage.record_event(@game_table, typed? ? :initiative_typed : :initiative_rolled,
                               label: @rule["label"], character: character.name, character_id: character.id,
                               notation: result.notation, **DiceRolls::Animation.params(result))
    end
  end
end
