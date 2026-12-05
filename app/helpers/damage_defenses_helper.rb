# What the defenses of a target did to the damage of an attack (DamageDefenses), said in the feed after the damage
# (GameRoomChatHelper#chat_event_text)
module DamageDefensesHelper
  # « (résistance, 9 lancés) »; nothing when none changed it, or on a line written before them
  def chat_damage_defense_text(params)
    defenses = Array(params["defenses"])
    return "" if defenses.empty?

    t("game_rooms.chat.damage_defense", rolled: params["rolled_damage"],
                                        defenses: defenses.map { |kind| t("game_rooms.chat.damage_defenses.#{kind}") }
                                                          .to_sentence)
  end
end
