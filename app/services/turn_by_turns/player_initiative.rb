module TurnByTurns
  class PlayerInitiative
    class NotAwaited < StandardError; end
    class InvalidDie < StandardError; end
    class TypedDieRefused < StandardError; end

    def initialize(participation, typed_die: nil, random: Random.new)
      @participation = participation
      @game_table = participation.game_table
      @rule = @game_table.dice_rolls["initiative"]
      @typed_die = typed_die
      @random = random
    end

    # The die and the total, once rolled: the window shows them (game_rooms/_initiative_prompt)
    attr_reader :result

    def sides
      @rule["sides"]
    end

    def awaited?
      awaited_token.present?
    end

    def call
      token = awaited_token
      raise NotAwaited unless token

      @result = rolled_result(token.character)
      raise NotAwaited unless AwaitedInitiative.new(@game_table).fill(token, @result.total)

      record(token.character, @result)
    end

    private

    def awaited_token
      character = @participation.character
      AwaitedInitiative.new(@game_table).token_of(character) if character&.complete?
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

    # Only where the game master allows dice typed by hand (manual_dice_rolls), like the panel « Dés »
    def typed_die_value
      raise TypedDieRefused unless @game_table.manual_dice_rolls?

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
