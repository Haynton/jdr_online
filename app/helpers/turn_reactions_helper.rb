# « Réaction » on the card of a player while another fighter plays (decision of Anthony, 5 December: « sorts +
# attaque »): a square of the turn that opens the window of the reaction (game_tables/board_tokens/reactions/new), an
# attack of opportunity with a melee weapon (TurnAttacks::WeaponAttack, opportunity: true) and the spells cast out of
# the turn (ReactionOffers::Choices). Greyed once the reaction is used; it comes back when its turn starts again
module TurnReactionsHelper
  FRAME = "turn-reaction".freeze
  BUTTON_ID_PREFIX = "turn-reaction-".freeze

  def turn_reaction_button_id(token) = "#{BUTTON_ID_PREFIX}#{token.id}"

  # The token of the player's own card while another fighter plays and a reaction is offered to it; nil otherwise
  def card_reaction_token(game_room, group)
    token = group.fighters.first.token
    turn_by_turn = game_room.game_table.turn_by_turn
    return unless token && turn_by_turn&.running? && turn_by_turn.current_board_token_id != token.id

    token if turn_reaction_offered?(token)
  end

  def turn_reaction_offered?(token)
    token.character.pc? && (opportunity_attack_offered?(token) || reaction_spells_known?(token))
  end

  # Every action a reaction may spend already used: the button stays, greyed, saying why
  def turn_reaction_spent?(token)
    keys = turn_reaction_keys(token)
    keys.any? && keys.all? { |key| token.turn_action_spent?(key) }
  end

  def opportunity_attack_offered?(token)
    game_table = token.character.game_table
    game_table.weapon_attacks.present? && game_table.weapon_attack_rules["opportunity_turn_action"].present?
  end

  # The weapons of an attack of opportunity: those of melee, each with its place in the list of the weapons, which
  # the attack names (TurnAttacks::WeaponAttack); never a strike of a bonus action (its own turn_action)
  def opportunity_attack_lines(token)
    CharacterSheets::WeaponAttacks.new(token.character).call.each_with_index
                                  .reject { |line, _index| line["ranged"] || line["turn_action"] }
                                  .map { |line, index| [TurnAttacks.in_melee_only(line), index] }
  end

  # Nothing to play: no attack of opportunity, no spell to cast now (no slot left, the reaction used)
  def turn_reaction_empty?(token)
    !opportunity_attack_offered?(token) && reaction_choices(token).empty?
  end

  private

  def reaction_spells_known?(token)
    spell_casting = token.character.game_table.spell_casting
    token.character.spells.to_a.any? { |spell| spell_casting.out_of_turn_action_of(spell) }
  end

  def turn_reaction_keys(token)
    game_table = token.character.game_table
    keys = game_table.spell_casting.out_of_turn_actions
    keys += [game_table.weapon_attack_rules["opportunity_turn_action"]] if opportunity_attack_offered?(token)
    keys.compact.uniq
  end
end
