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
  # Out of reach, a target stays in the list (the player sees why), greyed out and not chosen
  TARGET_OUT_CLASSES = "opacity-50 cursor-not-allowed".freeze

  # The button « Attaquer » of the card of the turn: a player's character of a template whose weapons attack
  def turn_attack_offered?(token)
    token.character.pc? && token.character.game_table.weapon_attacks.present?
  end

  # Its action already used: the button stays, greyed, saying why
  def turn_attack_spent?(token)
    key = token.character.game_table.weapon_attack_rules["turn_action"]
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
end
