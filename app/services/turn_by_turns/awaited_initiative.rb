module TurnByTurns
  # The rolls of initiative a turn by turn waits for: during a preparation with initiative, a fighter (a token in the
  # order) without a roll yet. The window of a player (PlayerInitiative) and the panel « Dés »
  # (DiceRolls::InitiativeRecorder) fill them; out of such a preparation, nothing is awaited and both refuse
  class AwaitedInitiative
    def initialize(game_table)
      @game_table = game_table
    end

    def token_of(character)
      awaited_tokens.find_by(character:) if character
    end

    def characters
      awaited_tokens.includes(:character).map(&:character).uniq
    end

    # The total saved on the token, which slips to its place; under the lock of the turn by turn, one change of the
    # order at a time. False when the token got a roll meanwhile
    def fill(token, total)
      @game_table.turn_by_turn.with_lock do
        next false if token.reload.initiative

        token.update_columns(initiative: total)
        Order.new(@game_table).place_by_roll(token)
        true
      end
    end

    private

    def awaited_tokens
      board_map = @game_table.board_game_map
      return BoardToken.none unless awaiting_rolls? && board_map

      board_map.board_tokens.where(initiative: nil).where.not(turn_position: nil).reorder(:turn_position)
    end

    def awaiting_rolls?
      turn_by_turn = @game_table.turn_by_turn
      turn_by_turn&.preparing? && turn_by_turn.with_initiative && @game_table.dice_rolls["initiative"].present?
    end
  end
end
