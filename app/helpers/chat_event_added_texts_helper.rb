# What a line of the feed adds after its own text, in the language of each reader
# (ChatEventTextsHelper#chat_event_text): the defenses of a target against a damage, the modes of a d20, the hit
# points a spell or a potion gave back, a critical hit, the feature that changed a damage (Evasion)
module ChatEventAddedTextsHelper
  def chat_event_added_texts(params)
    { "defense_text" => chat_damage_defense_text(params), "mode_text" => weapon_attack_conditions_text(params),
      "healing_text" => chat_healing_text(params),
      "critical_text" => (params["critical"] ? t("game_rooms.chat.critical") : ""),
      "feature_text" => (params["feature"] ? t("game_rooms.chat.feature", name: params["feature"]) : "") }
  end

  # « : Brunhild récupère 7 PV (2d4+3) », nothing when it healed none. A hit die spent keeps a number under the same key
  # (its own sentence says it): only a list of healings is read here
  def chat_healing_text(params)
    healed = params["healed"]
    return "" unless healed.is_a?(Array)

    healings = healed.map { |healing| t("game_rooms.chat.healing_of", **healing.symbolize_keys) }
    healings.empty? ? "" : t("game_rooms.chat.healing", healings: healings.to_sentence)
  end
end
