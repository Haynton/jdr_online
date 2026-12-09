module RollRequests
  # The fighter a roll is asked because of (RollRequest#origin_character), from the card of its turn: only the one whose
  # turn it is, a creature or a player's character, else nobody
  class Origin
    def initialize(game_table, token_id)
      @game_table = game_table
      @token_id = Integer(token_id.to_s, exception: false)
    end

    def character
      token = @game_table.turn_by_turn&.current_board_token
      token.character if token && token.id == @token_id
    end
  end
end
