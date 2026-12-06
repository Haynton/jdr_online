# The window « Attaquer » of the card of a player's turn (game_tables/board_tokens/weapon_attacks/new, decisions of
# 4 December): the weapons they hold, then the creatures each reaches, in the tiles of « Demander un jet »
# (RollRequestDialogHelper), one same art direction for the choices of the room
module TurnAttacksHelper
  FRAME = "turn-attack".freeze
  STATUS_KEYS = {
    normal: "game_tables.board_tokens.weapon_attacks.new.status.normal",
    long: "game_tables.board_tokens.weapon_attacks.new.status.long",
    out: "game_tables.board_tokens.weapon_attacks.new.status.out"
  }.freeze
  # What the window of dice of the attack says once its die stops (weapon_attacks/_roll_window), by its line in the feed
  ROLL_WINDOW_SCOPE = "game_tables.board_tokens.weapon_attacks.roll_window".freeze
  ROLL_RESULT_KEYS = {
    "weapon_attack_hit" => "#{ROLL_WINDOW_SCOPE}.hit",
    "weapon_attack_critical" => "#{ROLL_WINDOW_SCOPE}.critical",
    "weapon_attack_missed" => "#{ROLL_WINDOW_SCOPE}.missed"
  }.freeze
  # The dice a player adds to or takes away from their d20 (TurnAttacks::RollChoices::BONUS_DICE), by their key in
  # the window (game_rooms/_attack_roll_choices)
  BONUS_DICE_CHOICES = { "" => "none", "+1d4" => "blessing", "-1d4" => "bane" }.freeze
  # Out of reach, a target stays in the list (the player sees why), greyed out and not chosen
  TARGET_OUT_CLASSES = "opacity-50 cursor-not-allowed".freeze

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
    key.present? && token.turn_action_spent?(key)
  end

  # « +5 · 1d8+3 tranchants »
  def turn_attack_line_text(line)
    [format("%+d", line["to_hit"].to_i), line["damage"]].compact_blank.join(" · ")
  end

  # How far it strikes: « Corps à corps 1,5 m », « 24/96 m », or both for a weapon thrown (a dagger)
  def turn_attack_reach_text(game_table, line)
    grid = game_table.grid
    unit = grid["unit"]
    melee = t("game_tables.board_tokens.weapon_attacks.new.melee",
              distance: turn_attack_number([line["reach"].to_d, grid["cell_length"].to_d].max), unit:)
    range = turn_attack_range_text(line, unit)
    return range if line["ranged"]

    [melee, range].compact.join(" · ")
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

  def turn_attack_range_text(line, unit)
    return unless line["range_normal"]

    t("game_tables.board_tokens.weapon_attacks.new.range", normal: turn_attack_number(line["range_normal"].to_d),
                                                           long: turn_attack_number(line["range_long"].to_d), unit:)
  end

  def turn_attack_number(value)
    number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
  end

  def weapon_attack_result_text(chat_message)
    t(ROLL_RESULT_KEYS.fetch(chat_message.event_key))
  end

  # The d20 for its card (shared/_dice_roll_card): the die of a blessing counted in its bonus, the card adding up to the
  # total of the attack (« 16 + 7 = 23 »), the lines under it saying what makes it
  def weapon_attack_card_roll(params)
    roll = params["to_hit_roll"]
    roll.merge("bonus" => roll["bonus"].to_i + params.dig("bonus_die", "total").to_i, "total" => params["to_hit"])
  end

  # Under the result: the armour class, to the game master only, the bonus and the die added
  def weapon_attack_roll_details(params, game_master:)
    [(weapon_attack_armor_class_text(params) if game_master), weapon_attack_bonus_text(params),
     weapon_attack_bonus_die_text(params, "#{ROLL_WINDOW_SCOPE}.bonus_die")].compact
  end

  # « 17 contre une CA de 13 », for the game master: the players never read the armour class of a creature
  def weapon_attack_armor_class_text(params)
    return if params["armor_class"].nil?

    t("#{ROLL_WINDOW_SCOPE}.against_armor_class", total: params["to_hit"], armor_class: params["armor_class"])
  end

  # « +5 à l'attaque, +2 de bonus », when the player added a bonus of the situation
  def weapon_attack_bonus_text(params)
    bonus = params["situational_bonus"]
    return unless bonus

    attack = params.dig("to_hit_roll", "bonus").to_i - bonus
    t("#{ROLL_WINDOW_SCOPE}.bonus", attack: format("%+d", attack), bonus: format("%+d", bonus))
  end

  # « +1d4 : 3 », the die of a blessing rolled
  def weapon_attack_bonus_die_text(params, key)
    die = params["bonus_die"]
    t(key, notation: die["notation"].sub("-", "−"), total: die["total"]) if die
  end

  # « 9 dégâts tranchants (1d8+3 : 6) », after a hit
  def weapon_attack_damage_text(params)
    roll = params["damage_roll"]
    return weapon_attack_flat_damage_text(params) unless roll

    t("#{ROLL_WINDOW_SCOPE}.damage", damage: params["damage"], kind: params["damage_kind"],
                                     notation: roll["notation"], dice: roll["dice"].join(", "))
  end

  # « 4 dégâts contondants », a damage without dice (an unarmed strike)
  def weapon_attack_flat_damage_text(params)
    return unless params["flat_damage"]

    t("#{ROLL_WINDOW_SCOPE}.flat_damage", damage: params["damage"], kind: params["damage_kind"])
  end
end
