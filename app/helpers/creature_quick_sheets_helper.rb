# The quick sheet of an NPC or an enemy in the strip of the fighters (game_rooms/_combat_sheet), for the game master
# (decision of Anthony, 2 December: « Fiche complète », branch 2), and the tab « En jeu » of its window: what serves in
# a fight, read in the sheet of its character (each copy has its own), placed on the board or not. Every field is the
# template's, found by its type, never by its key; the armour class is in its gold box (the field its template places
# there, GameRoomPlaces)
module CreatureQuickSheetsHelper
  # Its numbers beside the armour class (its speed), as the boxes of a player's (game_rooms/_stat_box)
  # owner_key: « token-34 » on its card, « npc-12 » in its window
  def creature_stats(character, owner_key)
    defense_field = character.defense_field
    creature_fields(character).filter_map do |field|
      value = character.sheet.to_h[field["key"]]
      next unless field["type"] == "number" && field != defense_field && value

      { short_label: field["abbreviation"] || field["label"], label: field["label"],
        value: FieldTypes.of(field).summary_text(value, field), id: "#{owner_key}-stat-#{field['key']}" }
    end
  end

  # Where the − and + of its hit points send them, and the key of what they replace (game_rooms/_creature_hit_points):
  # in its window, its character, placed on the board or not; on its card, its token
  def creature_hit_points_target(fighter, in_window:)
    character = fighter.character
    return ["npc-#{character.id}", game_table_npc_hit_points_path(character.game_table, character)] if in_window

    ["token-#{fighter.token.id}", game_table_board_token_hit_points_path(character.game_table, fighter.token)]
  end

  # Its abilities, each with its score and its modifier by the rule of its field (ModifierRules)
  def creature_abilities(character)
    creature_fields(character).filter_map do |field|
      score = character.sheet.to_h[field["key"]]
      next unless field["type"] == "ability" && score.is_a?(Integer)

      { short_label: field["abbreviation"] || field["label"], label: field["label"], score: score,
        modifier: ModifierRules.modifier(score, field["modifier"]) }
    end
  end

  # The section of the template the abilities are in (« Caractéristiques »)
  def abilities_section_title(character)
    creature_fields(character).find { |field| field["type"] == "ability" }&.dig("section")
  end

  # Its short texts and its lists filled in (skills, senses, languages, resistances...): a line each, a list by the
  # names of its options (« feu et poison »). The long texts (traits, actions) are for its whole sheet
  def creature_details(character)
    creature_fields(character).filter_map do |field|
      value = character.sheet.to_h[field["key"]]
      next unless detail_field?(field) && value.present?

      { label: field["label"], value: FieldTypes.of(field).summary_text(value, field) }
    end
  end

  private

  def detail_field?(field)
    (field["type"] == "text" && field["short"]) || field["type"] == "picks"
  end

  def creature_fields(character)
    character.game_table.npc_sheet_fields
  end
end
