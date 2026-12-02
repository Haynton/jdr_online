module TurnByTurns
  class TokenInitiative
    def initialize(game_table, random: Random.new)
      @rule = game_table.dice_rolls["initiative"]
      @random = random
    end

    def roll(token)
      return unless @rule

      modifier = DiceRolls::InitiativeModifier.new(@rule).of(token.character)
      DiceRolls::Roller.new(count: 1, sides: @rule["sides"], bonus: modifier, random: @random).call.total
    end
  end
end
