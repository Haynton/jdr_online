# What a fighter may do on its turn besides moving, as the template declares it (character_fields.turn_actions,
# decision of 4 December: « Action », « Action bonus », « Réaction », « Interaction »). The player marks one used on the
# card of their turn (played in the story); only the game master gives one back. All come back when its turn starts
# again (TurnByTurn), like its moves
module TokenTurnActions
  extend ActiveSupport::Concern

  def turn_actions
    character.game_table.turn_actions
  end

  # Counted on the turn of a player's character or of a companion, like its moves (TokenMovement)
  def turn_actions_counted_on_its_turn?
    its_turn? && (character.pc? || character.companion?) && turn_actions.any?
  end

  def turn_action_spent?(key)
    turn_actions_spent.include?(key)
  end

  def turn_actions_left?
    turn_actions.any? { |turn_action| !turn_action_spent?(turn_action["key"]) }
  end

  # Marked used by the player, on its turn only: false for an action the template does not declare, one already used
  # or when its turn has passed. Under the lock of the turn by turn, then of the token (the order of TokenMovement)
  def spend_turn_action_as_a_player(key)
    transaction do
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: character.game_table_id)
      lock!
      next false unless turn_by_turn&.running? && turn_by_turn.current_board_token_id == id

      spend_turn_action(key)
    end
  end

  # Given back by the game master, whenever they like
  def give_back_turn_action(key)
    with_lock { update!(turn_actions_spent: turn_actions_spent - [key]) }
  end

  private

  def spend_turn_action(key)
    return false unless declared_turn_action?(key) && !turn_action_spent?(key)

    update!(turn_actions_spent: turn_actions_spent + [key])
  end

  def declared_turn_action?(key)
    turn_actions.any? { |turn_action| turn_action["key"] == key }
  end
end
