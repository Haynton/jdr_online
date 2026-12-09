# What a fighter may do on its turn besides moving, as the template declares it (character_fields.turn_actions,
# decision of 4 December: « Action », « Action bonus », « Réaction », « Interaction »). The player marks one used on the
# card of their turn (played in the story); only the game master gives one back. All come back when its turn starts
# again (TurnByTurn), like its moves. An NPC or an enemy has them too, on the card of its turn for the game master
# (decision of Anthony, 5 December: « les ennemis n'ont pas des actions ? »), and its attacks are counted: as many as
# its action « Attaquer » makes (the number field its attacks name, per_action_from: « Attaques multiples »), the first
# spending that action (TurnAttacks::CreatureAttackCount). An action gained on its turn (Action Surge) is one more of
# its key in extra_turn_actions: a key is spent once it is in turn_actions_spent as many times as the fighter has it
module TokenTurnActions
  extend ActiveSupport::Concern

  def turn_actions
    character.game_table.turn_actions
  end

  # Counted on the turn of any fighter
  def turn_actions_counted_on_its_turn?
    its_turn? && turn_actions.any?
  end

  # The action of the turn an attack spends (weapon_attacks.turn_action), nil when the template names none
  def attack_turn_action
    key = character.game_table.weapon_attack_rules["turn_action"]
    key if declared_turn_action?(key)
  end

  # The attacks of a creature's sheet, each with its place in it (the attack chosen in « Attaquer » is sent by it)
  def creature_attacks
    attacks_field = character.game_table.npc_sheet_fields.find { |field| field["type"] == FieldTypes::Attacks::KEY }
    Array(sheet_in_play[attacks_field&.dig("key")]).each_with_index.select { |attack, _index| attack.is_a?(Hash) }
  end

  # How many attacks the action « Attaquer » makes: the Extra Attack of a player's character
  # (CharacterSheets::AttacksPerAction), the number the sheet of a creature gives, 1 without it
  def attacks_per_action
    return CharacterSheets::AttacksPerAction.new(character).count if character.pc?

    attacks_field = character.game_table.npc_sheet_fields.find { |field| field["type"] == FieldTypes::Attacks::KEY }
    key = attacks_field&.dig("per_action_from")
    [key ? sheet_in_play[key].to_i : 0, 1].max
  end

  # An attack of a creature is counted on its turn, when the template names the action it spends
  def creature_attacks_counted?
    !character.pc? && !character.companion? && its_turn? && attack_turn_action.present?
  end

  # How many of an action of the turn it has on this turn: one, and those gained
  def turn_actions_available(key)
    1 + extra_turn_actions.count(key)
  end

  def turn_actions_spent_count(key)
    turn_actions_spent.count(key)
  end

  # One more of an action of the turn, on this turn only (GeneralActionEffects::ExtraAction)
  def gain_turn_action(key)
    update!(extra_turn_actions: extra_turn_actions + [key])
  end

  def lose_turn_action(key)
    update!(extra_turn_actions: without_one(extra_turn_actions, key))
  end

  def turn_actions_spent_but_one(key)
    without_one(turn_actions_spent, key)
  end

  # Its first attack while that action is left, the next ones while its « Attaques multiples » allow them
  def creature_attack_left?
    return true unless creature_attacks_counted?

    action_attack_left?
  end

  # Its first attack while the action of an attack is left, the next ones while its attacks per action allow them
  # An action under way while its attacks are not all made, else another one of that action left (Action Surge)
  def action_attack_left?
    return true unless (attacks_made % attacks_per_action).zero?

    !turn_action_spent?(attack_turn_action)
  end

  # Whether an attack that spends key may still be made: the action of an attack counts its attacks
  def attack_left_with?(key)
    key == attack_turn_action ? action_attack_left? : !turn_action_spent?(key)
  end

  # key spent by an attack, counted when it is the action of an attack (Extra Attack); false when none is left
  def spend_for_an_attack(key)
    return false unless attack_left_with?(key)
    return count_an_attack if key == attack_turn_action

    update!(turn_actions_spent: turn_actions_spent + [key])
  end

  # One attack of its action counted, an action spent with the first of each round of its attacks
  def count_an_attack
    spent = (attacks_made % attacks_per_action).zero? ? turn_actions_spent + [attack_turn_action] : turn_actions_spent
    update!(attacks_made: attacks_made + 1, turn_actions_spent: spent)
  end

  # One attack undone: its action comes back with the first of its round
  def take_back_an_attack
    attacks = attacks_made - 1
    spent = (attacks % attacks_per_action).zero? ? turn_actions_spent_but_one(attack_turn_action) : turn_actions_spent
    update!(attacks_made: attacks, turn_actions_spent: spent)
  end

  def turn_action_spent?(key)
    turn_actions_spent_count(key) >= turn_actions_available(key)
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

  # Given back by the game master, whenever they like, one at a time; the action an attack spends gives back the
  # attacks of its last round
  def give_back_turn_action(key)
    with_lock do
      attacks = key == attack_turn_action ? attacks_of_the_rounds_before : attacks_made
      update!(turn_actions_spent: turn_actions_spent_but_one(key), attacks_made: attacks)
    end
  end

  private

  def attacks_of_the_rounds_before
    return 0 if attacks_made.zero?

    ((attacks_made - 1) / attacks_per_action) * attacks_per_action
  end

  def without_one(keys, key)
    index = keys.index(key)
    index ? keys.dup.tap { |list| list.delete_at(index) } : keys
  end

  def spend_turn_action(key)
    return false unless declared_turn_action?(key) && !turn_action_spent?(key)

    update!(turn_actions_spent: turn_actions_spent + [key])
  end

  def declared_turn_action?(key)
    turn_actions.any? { |turn_action| turn_action["key"] == key }
  end
end
