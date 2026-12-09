module RollRequests
  # A roll asked from the card of a creature's turn with a damage (a dragon's breath): the creature spends its action,
  # as its attack would (weapon_attacks.turn_action). Only the creature whose turn it is, never a player's character
  class CreatureActionSpent
    def initialize(game_table, token_id)
      @game_table = game_table
      @token_id = token_id.to_i
    end

    # The token whose action was spent, nil when nothing was
    def call
      token = @game_table.turn_by_turn&.current_board_token
      return unless token && token.id == @token_id && !token.character.pc?

      key = token.attack_turn_action
      token if key && token.spend_turn_action_as_a_player(key)
    end
  end
end
