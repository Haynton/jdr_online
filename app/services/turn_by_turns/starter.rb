module TurnByTurns
  class Starter
    def initialize(game_table, with_initiative:, random: Random.new)
      @game_table = game_table
      @rule = game_table.dice_rolls["initiative"]
      @with_initiative = with_initiative && @rule.present?
      @random = random
    end

    def call
      GameTable.transaction do
        turn_by_turn = @game_table.create_turn_by_turn!(with_initiative: @with_initiative)
        place_the_fighters
        Order.new(@game_table).sort_by_rolls if @with_initiative
        turn_by_turn
      end
    end

    private

    def place_the_fighters
      board_tokens.update_all(initiative: nil, turn_position: nil)
      fighters.each_with_index do |token, position|
        token.update_columns(turn_position: position, initiative: initiative_of(token))
      end
    end

    def board_tokens
      @game_table.board_game_map&.board_tokens || BoardToken.none
    end

    def fighters
      board_tokens.where(hidden: false).includes(:character).sort_by { |token| resting_order_key(token) }
    end

    def resting_order_key(token)
      [token.character.pc? ? 0 : 1, token.displayed_name, token.placement.to_i]
    end

    def initiative_of(token)
      return unless @with_initiative && !token.character.pc?

      modifier = DiceRolls::InitiativeModifier.new(@rule).of(token.character)
      DiceRolls::Roller.new(count: 1, sides: @rule["sides"], bonus: modifier, random: @random).call.total
    end
  end
end
