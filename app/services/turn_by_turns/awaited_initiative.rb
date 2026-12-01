module TurnByTurns
  # The rolls of initiative a turn by turn with initiative waits for: a fighter (a token in the order) without a roll
  # yet, during the preparation or, a player's character come as a reinforcement, during the turns (which pause until
  # it rolls, decision of 1 December; a creature come then is rolled at once by the server). The window of a player
  # (PlayerInitiative) and the panel « Dés » (DiceRolls::InitiativeRecorder) fill them; out of a turn by turn with
  # initiative, nothing is awaited and both refuse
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

    def any?
      awaited_tokens.exists?
    end

    def awaiting_rolls?
      turn_by_turn = @game_table.turn_by_turn
      turn_by_turn.present? && turn_by_turn.with_initiative && @game_table.dice_rolls["initiative"].present?
    end

    # The total saved on the token, which slips to its place (during the turns, among those who have not played yet);
    # under the lock of the turn by turn, one change of the order at a time. False when the token got a roll meanwhile
    def fill(token, total)
      turn_by_turn = @game_table.turn_by_turn
      turn_by_turn.with_lock do
        next false if token.reload.initiative

        token.update_columns(initiative: total)
        current = turn_by_turn.current_board_token if turn_by_turn.running?
        Order.new(@game_table).place_by_roll(token, after: current)
        true
      end
    end

    private

    def awaited_tokens
      board_map = @game_table.board_game_map
      return BoardToken.none unless awaiting_rolls? && board_map

      board_map.board_tokens.where(initiative: nil).where.not(turn_position: nil).reorder(:turn_position)
    end
  end
end
