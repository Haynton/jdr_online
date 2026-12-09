# What the window of dice of a weapon attack says once its die stops (game_tables/board_tokens/weapon_attacks/
# _roll_window), and the chat after it: hit or missed, the d20 and its bonuses, the damage
module WeaponAttackRollsHelper
  # What the window of dice of the attack says once its die stops (weapon_attacks/_roll_window), by its line in the feed
  ROLL_WINDOW_SCOPE = "game_tables.board_tokens.weapon_attacks.roll_window".freeze
  ROLL_RESULT_KEYS = {
    "weapon_attack_hit" => "#{ROLL_WINDOW_SCOPE}.hit",
    "weapon_attack_critical" => "#{ROLL_WINDOW_SCOPE}.critical",
    "weapon_attack_missed" => "#{ROLL_WINDOW_SCOPE}.missed"
  }.freeze

  # A hit whose dice of damage the player has yet to roll (TurnAttacks::WeaponDamage), in the feed
  DAMAGE_PENDING_TEXTS = {
    "weapon_attack_hit" => "game_rooms.chat.events.weapon_attack_hit_pending",
    "weapon_attack_critical" => "game_rooms.chat.events.weapon_attack_critical_pending"
  }.freeze

  def weapon_attack_result_text(chat_message)
    t(ROLL_RESULT_KEYS.fetch(chat_message.event_key))
  end

  def weapon_damage_pending?(chat_message)
    chat_message.event_params["damage_pending"] == true
  end

  # A hit of the player whose damage is still to roll: a room drawn again keeps « Lancer les dégâts » open
  def weapon_damage_waiting_line(game_room)
    character = game_room.own_character
    TurnAttacks::WeaponDamage.waiting_line(character) if character
  end

  def weapon_damage_pending_text_key(line)
    DAMAGE_PENDING_TEXTS[line.event_key] if weapon_damage_pending?(line)
  end

  # « Dégâts : 1d8+3 », under « Lancer les dégâts »; its dice twice on a critical hit
  def weapon_damage_to_roll_text(chat_message)
    params = chat_message.event_params
    key = chat_message.event_key == "weapon_attack_critical" ? "damage_to_roll_critical" : "damage_to_roll"
    t("#{ROLL_WINDOW_SCOPE}.#{key}", notation: params["damage_notation"])
  end

  # The d20 for its card (shared/_dice_roll_card): the die of a blessing counted in its bonus, the card adding up to the
  # total of the attack (« 16 + 7 = 23 »), the lines under it saying what makes it
  def weapon_attack_card_roll(params)
    roll = params["to_hit_roll"]
    roll.merge("bonus" => roll["bonus"].to_i + params.dig("bonus_die", "total").to_i, "total" => params["to_hit"])
  end

  # « Avantage : À terre » under the title of a window of dice, from the start: why two d20 roll
  def attack_roll_mode_line(params)
    text = attack_mode_text(params)
    tag.p(text, class: "mt-1 text-xs font-bold tracking-[0.08em] text-brass uppercase") if text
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
