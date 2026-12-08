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
    token.character.pc? &&
      (opportunity_attack_offered?(token) || reaction_spells_known?(token) || described_reaction_offered?(token))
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
    !opportunity_attack_offered?(token) && !described_reaction_offered?(token) && reaction_choices(token).empty?
  end

  # The window opens on the attack of opportunity when there is one, else on the described reaction; each spell is
  # its own formaction, and the described one takes the submit button once chosen (described_reaction_controller.js)
  def turn_reaction_form_url(token, opportunity)
    game_table = token.character.game_table
    return game_table_board_token_opportunity_attack_path(game_table, token) if opportunity
    return game_table_board_token_described_reaction_path(game_table, token) if described_reaction_offered?(token)

    game_table_board_token_reaction_cast_path(game_table, token)
  end

  # The target chosen on the board and « Bonus… », as in « Attaquer »; nothing to aim at without a melee weapon
  def turn_reaction_form_data(token, lines, words)
    data = described_reaction_form_data(token)
    return data if lines.empty?

    { controller: "turn-attack-form unfold #{data[:controller]}".strip, turn_attack_form_attacker_value: token.id,
      turn_attack_form_words_value: words,
      unfold_more_label_value: t("game_tables.board_tokens.weapon_attacks.new.more"),
      unfold_less_label_value: t("game_tables.board_tokens.weapon_attacks.new.less"),
      action: "room-board:aim-token@window->turn-attack-form#aimFromBoard #{data[:action]}".strip }
      .merge(data.except(:controller, :action))
  end

  # « Le Gobelin joue. », above the list; nothing said of a creature hidden from the players
  def turn_reaction_playing_text(token)
    playing = token.character.game_table.turn_by_turn&.current_board_token
    return if playing.nil? || playing.hidden?

    t("game_tables.board_tokens.reactions.new.playing", name: playing.numbered_name)
  end

  def turn_reaction_first_step(token, lines, words)
    return t("game_tables.board_tokens.reactions.new.step") if lines.empty?

    reachable = TurnAttacks::Targets.new(token).call(lines.first.first).any?(&:reachable?)
    reachable ? words[:pick] : words[:nobody]
  end

  def opportunity_attack_spent?(token)
    token.turn_action_spent?(opportunity_turn_action(token))
  end

  # On the right of its line: « Rapière · 1,5 m », or « Réaction utilisée »
  def opportunity_attack_side_text(token, line, spent:)
    return turn_window_spent_text(token.character.game_table, opportunity_turn_action(token)) if spent

    [line["name"], turn_attack_side_text(token, line, spent: false)].compact_blank.join(" · ")
  end

  def reaction_cast_url(token, choice)
    game_table_board_token_reaction_cast_path(token.character.game_table, token,
                                              spell: choice.spell["key"], slot: choice.slot)
  end

  # On the right of a spell: « Réaction · niv. 1 », the slot left out for a cantrip
  def reaction_spell_side_text(token, choice)
    game_table = token.character.game_table
    slot = (t("game_tables.board_tokens.reactions.spells.slot", level: choice.slot_level) if choice.slot_level)
    [turn_window_action_name(game_table, choice.turn_action), slot].compact.join(" · ")
  end

  private

  def opportunity_turn_action(token)
    token.character.game_table.weapon_attack_rules["opportunity_turn_action"]
  end

  def reaction_spells_known?(token)
    spell_casting = token.character.game_table.spell_casting
    token.character.spells.to_a.any? { |spell| spell_casting.out_of_turn_action_of(spell) }
  end

  def turn_reaction_keys(token)
    game_table = token.character.game_table
    keys = game_table.spell_casting.out_of_turn_actions
    keys += [game_table.weapon_attack_rules["opportunity_turn_action"]] if opportunity_attack_offered?(token)
    keys += [game_table.improvised_reaction["turn_action"]] if described_reaction_offered?(token)
    keys.compact.uniq
  end
end
