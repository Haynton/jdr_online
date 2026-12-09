# The window « Attaquer » of the card of a player's turn (game_tables/board_tokens/weapon_attacks/new, decisions of
# 4 December): the weapons they hold, then the creatures each reaches, in the tiles of « Demander un jet »
# (RollRequestDialogHelper), one same art direction for the choices of the room
module TurnAttacksHelper
  FRAME = "turn-attack".freeze
  DIALOG_ID = "turn-attack-dialog".freeze
  STATUS_KEYS = {
    normal: "game_tables.board_tokens.weapon_attacks.new.status.normal",
    long: "game_tables.board_tokens.weapon_attacks.new.status.long",
    out: "game_tables.board_tokens.weapon_attacks.new.status.out"
  }.freeze
  # The dice a player adds to or takes away from their d20 (TurnAttacks::RollChoices::BONUS_DICE), by their key in
  # the window (game_rooms/_attack_roll_choices)
  BONUS_DICE_CHOICES = { "" => "none", "+1d4" => "blessing", "-1d4" => "bane" }.freeze
  # Out of reach, a target stays in the list (the player sees why), greyed out and not chosen
  TARGET_OUT_CLASSES = "opacity-50 cursor-not-allowed".freeze
  # The target of a weapon, chosen on the board: shown once one is chosen (or reached by the keyboard), out of the flow
  # until then so that the window keeps no empty gap. The margin under its legend goes on the line after it: a legend
  # keeps none in a fieldset
  TARGET_PANEL_CLASSES = "group/target flex min-w-0 flex-col not-has-[:checked,:focus-visible]:absolute " \
                         "[&>legend~*]:mt-1.5".freeze

  # The button « Attaquer » of the card of the turn: a player's character of a template whose weapons attack
  def turn_attack_offered?(token)
    token.character.pc? && token.character.game_table.weapon_attacks.present?
  end

  # Its action already used, and the bonus action of a strike of the Martial Arts too: the button stays, greyed,
  # saying why
  def turn_attack_spent?(token)
    lines = CharacterSheets::WeaponAttacks.new(token.character).call
    return turn_attack_line_spent?(token, {}) if lines.empty?

    lines.all? { |line| turn_attack_line_spent?(token, line) }
  end

  def turn_attack_line_spent?(token, line)
    key = line["turn_action"] || token.character.game_table.weapon_attack_rules["turn_action"]
    key.present? && !token.attack_left_with?(key)
  end

  # « Attaque 2 sur 3 » when its action makes several attacks (Extra Attack, « Attaques multiples »): counted within
  # the action under way, from 1 again with an action gained (Action Surge); nil otherwise
  def attack_count_text(token)
    per_action = token.attacks_per_action
    return unless token.its_turn? && token.attack_turn_action && per_action > 1

    number = token.action_attack_left? ? (token.attacks_made % per_action) + 1 : per_action
    t("game_tables.board_tokens.attack_rolls.choose.attack_count", number:, count: per_action)
  end

  # « +5 · 1d8+3 tranchants »
  def turn_attack_line_text(line)
    [format("%+d", line["to_hit"].to_i), line["damage"]].compact_blank.join(" · ")
  end

  # On the right of its line: how far it strikes, short (« 1,5 m », « 24 m », « 1,5 m · 6 m » for a dagger thrown), or
  # once its action is spent, which one (« Action utilisée »)
  def turn_attack_side_text(token, line, spent:)
    return turn_attack_spent_text(token, line) if spent

    game_table = token.character.game_table
    melee = turn_attack_distance_text(game_table, [line["reach"].to_d, game_table.grid["cell_length"].to_d].max)
    range = (turn_attack_distance_text(game_table, line["range_normal"].to_d) if line["range_normal"])
    line["ranged"] ? range : [melee, range].compact.join(" · ")
  end

  def turn_attack_spent_text(token, line)
    game_table = token.character.game_table
    turn_window_spent_text(game_table, line["turn_action"] || game_table.weapon_attack_rules["turn_action"])
  end

  # What the window says to do now (turn_attack_form_controller.js): pick a creature lit on the board, another to
  # change, or nobody within reach of this weapon
  def turn_attack_step_words
    %i[pick change nobody].index_with { |key| t("game_tables.board_tokens.weapon_attacks.new.step.#{key}") }
  end

  # What to do first: the creature of the attack before already chosen (TurnAttacks::LastTarget), else pick one
  def turn_attack_first_step(reachable, aimed, words)
    return words[:nobody] if reachable.empty?

    aimed ? words[:change] : words[:pick]
  end

  # In the pill of the target chosen: « 1,5 m », or « 18 m · désavantage » at long range
  def turn_attack_aimed_text(game_table, target)
    distance = turn_attack_distance_text(game_table, target.distance)
    return distance unless target.status == :long

    "#{distance} · #{t('game_tables.board_tokens.weapon_attacks.new.long_short')}"
  end

  def turn_attack_distance_text(game_table, distance)
    t("game_rooms.board.move_distance", distance: turn_attack_number(distance), unit: game_table.grid["unit"])
  end

  def turn_attack_status_text(status)
    t(STATUS_KEYS.fetch(status))
  end

  def turn_attack_target_classes(target)
    "#{roll_request_field_choice_classes} #{TARGET_OUT_CLASSES unless target.reachable?}"
  end

  private

  def turn_attack_number(value)
    number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
  end
end
