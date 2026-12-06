module TurnAttacks
  # An attack of an NPC or an enemy rolled on its turn (« Toucher », decision of Anthony, 5 December: « nombre
  # d'attaques compté »): the first spends the action an attack spends (weapon_attacks.turn_action), the next ones are
  # its « Attaques multiples », as many as its sheet gives (TokenTurnActions#attacks_per_action); one more is Refused,
  # and so is a first attack once that action is spent (« Foncer »). Out of its turn, nothing is counted (an attack
  # of opportunity, a fight before the turns). Under the lock of the turn by turn, then of the token (the order of
  # TokenMovement): two clicks at once never attack more. Call it in the transaction that records the attack
  class CreatureAttackCount
    class Refused < StandardError; end

    def initialize(token)
      @token = token
    end

    # Whether it was counted
    def call
      TurnByTurn.lock.find_by(game_table_id: @token.character.game_table_id)
      @token.lock!
      return false unless @token.creature_attacks_counted?
      raise Refused unless @token.creature_attack_left?

      @token.update!(attacks_made: @token.attacks_made + 1, turn_actions_spent: turn_actions_spent)
      true
    end

    private

    def turn_actions_spent
      return @token.turn_actions_spent unless @token.attacks_made.zero?

      @token.turn_actions_spent + [@token.attack_turn_action]
    end
  end
end
