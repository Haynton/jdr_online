# What the defenses of a target did to the damage of an attack (DamageDefenses), said in the feed after the damage
# (ChatEventTextsHelper#chat_event_text); and the defenses of a player's character as its sheet names them
module DamageDefensesHelper
  # A stance, which grants its defenses, beside the numbers of a card (game_rooms/vitals/_stance), shaped as one of
  # them: the value over its label, in the colour of the button
  STANCE_CLASSES = "flex cursor-pointer flex-col items-center rounded-lg px-1.5 text-center " \
                   "disabled:cursor-not-allowed disabled:opacity-50".freeze

  # « (résistance, 9 lancés) »; nothing when none changed it, or on a line written before them
  def chat_damage_defense_text(params)
    defenses = Array(params["defenses"])
    return "" if defenses.empty?

    t("game_rooms.chat.damage_defense", rolled: params["rolled_damage"],
                                        defenses: defenses.map { |kind| t("game_rooms.chat.damage_defenses.#{kind}") }
                                                          .to_sentence)
  end

  # « Résistances : contondant, perforant et tranchant », by the fields of its sheet that list each kind (by_kind: the
  # types by kind of DamageDefenses::KINDS), else by those of the sheet of a creature (a table made before the player
  # sheet had them); a kind neither lists is left out
  def damage_defenses_text(character, by_kind)
    DamageDefenses::KINDS.filter_map do |kind|
      types = Array(by_kind.to_h[kind])
      field = damage_defense_field(character, kind)
      next unless field && types.any?

      t("game_rooms.vitals.damage_defenses.line", label: field["label"],
                                                  types: FieldTypes.of(field).summary_text(types, field))
    end.join(" · ")
  end

  # Why the stance cannot be taken now (CharacterStances#stance_refusal), in the words of the template: « Rage demande
  # Action bonus, déjà utilisée ce tour-ci. »; nil when it can
  def stance_refusal_text(character, stance)
    refusal = character.stance_refusal(stance) or return
    action = character.game_table.turn_actions.find { |turn_action| turn_action["key"] == stance["turn_action"] }

    t("game_rooms.vitals.stance.refusals.#{refusal}", stance: stance["label"],
                                                      action: action&.dig("label") || stance["turn_action"])
  end

  private

  def damage_defense_field(character, kind)
    (character.sheet_fields + character.game_table.npc_sheet_fields).find do |candidate|
      candidate["damage_defense"] == kind
    end
  end
end
