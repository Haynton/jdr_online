# What the feed says of the d20 of an attack (a player's, TurnAttacks::WeaponAttack, or a creature's,
# DiceRolls::CreatureAttackRecorder), after it: its mode and the conditions that gave it, the bonus and the die the
# player added, what the levels of the conditions of the attacker took (ChatEventTextsHelper#chat_event_text, mode_text)
module AttackConditionsTextHelper
  # « (Avantage, bonus +2, +1d4 : 3) » in the feed: the mode of the d20, the bonus and the die the player added
  def weapon_attack_conditions_text(params)
    bonus = params["situational_bonus"]
    bonus_text = t("game_rooms.chat.situational_bonus", bonus: format("%+d", bonus)) if bonus
    conditions = [attack_mode_text(params), bonus_text, condition_penalty_text(params),
                  weapon_attack_bonus_die_text(params, "game_rooms.chat.bonus_die")].compact
    conditions.empty? ? "" : " (#{conditions.join(', ')})"
  end

  # What the levels of the conditions of the attacker took from its d20 (« Épuisement 2 −4 »)
  def condition_penalty_text(params)
    penalty = params["condition_penalty"]
    return unless penalty

    t("game_rooms.chat.condition_penalty", conditions: penalty["conditions"].join(", "),
                                           penalty: "−#{penalty['value']}")
  end

  # The mode, with the conditions that gave it (« Avantage : À terre »)
  def attack_mode_text(params)
    mode, conditions = params.values_at("mode", "mode_conditions")
    return mode if mode.nil? || conditions.blank?

    t("game_rooms.chat.mode_with_conditions", mode:, conditions: conditions.join(", "))
  end
end
