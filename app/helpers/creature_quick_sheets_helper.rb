# The quick sheet of an NPC or an enemy in the strip of the fighters (game_rooms/_combat_sheet), for the game master
# (decision of Anthony, 2 December: « Fiche complète », branch 2): what serves in a fight, read in the sheet its token
# plays with (TokenHitPoints#sheet_in_play: each copy has its own). Every field is the template's, found by its type,
# never by its key; the armour class is in its gold box (the field its template places there, GameRoomPlaces)
module CreatureQuickSheetsHelper
  # Its numbers beside the armour class (its speed), as the boxes of a player's (game_rooms/_stat_box)
  def creature_stats(token)
    defense_field = token.character.defense_field
    creature_fields(token).filter_map do |field|
      value = token.sheet_in_play[field["key"]]
      next unless field["type"] == "number" && field != defense_field && value

      { short_label: field["abbreviation"] || field["label"], label: field["label"],
        value: FieldTypes.of(field).summary_text(value, field), id: "token-#{token.id}-stat-#{field['key']}" }
    end
  end

  # Its abilities, each with its score and its modifier by the rule of its field (ModifierRules)
  def creature_abilities(token)
    creature_fields(token).filter_map do |field|
      score = token.sheet_in_play[field["key"]]
      next unless field["type"] == "ability" && score.is_a?(Integer)

      { short_label: field["abbreviation"] || field["label"], label: field["label"], score: score,
        modifier: ModifierRules.modifier(score, field["modifier"]) }
    end
  end

  # The section of the template the abilities are in (« Caractéristiques »)
  def abilities_section_title(token)
    creature_fields(token).find { |field| field["type"] == "ability" }&.dig("section")
  end

  # Its short texts and its lists filled in (skills, senses, languages, resistances...): a line each, a list by the
  # names of its options (« feu et poison »). The long texts (traits, actions) are for its whole sheet
  def creature_details(token)
    creature_fields(token).filter_map do |field|
      value = token.sheet_in_play[field["key"]]
      next unless detail_field?(field) && value.present?

      { label: field["label"], value: FieldTypes.of(field).summary_text(value, field) }
    end
  end

  private

  def detail_field?(field)
    (field["type"] == "text" && field["short"]) || field["type"] == "picks"
  end

  def creature_fields(token)
    token.character.game_table.npc_sheet_fields
  end
end
