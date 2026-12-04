# The quick sheet of a fighter in the strip of the fighters, for the game master (game_rooms/_combat_sheet), and the
# panel « Ma fiche » of a player: what shows under its name and beside its gold box, read in the fields its template
# places there (GameRoomPlaces), never found by their keys
module CombatQuickSheetHelper
  # Under the name in the quick sheet: the choices of a player's character its template places there (GameRoomPlaces
  # subtitle: the class and the species, Anthony's request), then what the table gives (its level: « Druide · Elfe ·
  # Niveau 3 »), « PNJ » or « Ennemi » for a creature
  def combat_fighter_subtitle(fighter)
    return t("game_tables.npcs.kinds.#{fighter.character.kind}") unless fighter.side == :player

    character = fighter.character
    choices = GameRoomPlaces.fields(character.sheet_fields, "subtitle").filter_map do |field|
      value = character.sheet[field["key"]]
      class_levels_text(character, field) || (FieldTypes.of(field).summary_text(value, field) if value.present?)
    end
    (choices + combat_table_values(character)).join(" · ")
  end

  # The name of the gold box, from its field (« CA »: its abbreviation, else its label)
  def combat_defense_label(fighter)
    field = fighter.character.defense_field
    field["abbreviation"] || field["label"]
  end

  # Beside the armour class in the quick sheet of a player's character (decision of 26 November: what the game master
  # needs), the fields its template places there (GameRoomPlaces fighter_stat): its speed, its passive perception
  def combat_player_stats(character, computed)
    GameRoomPlaces.fields(character.sheet_fields, "fighter_stat").filter_map do |field|
      field["passive_base"] ? combat_passive_stat(field, computed) : own_quick_stat(character, field, computed)
    end
  end

  # The passive score of a bonus the game master compares in secret: its base (10) plus the bonus
  def combat_passive_stat(field, computed)
    bonus = computed[:values][field["key"]]
    return unless bonus

    label = t("game_rooms.combat_strip.passive", name: field["label"])
    { short_label: label, label: label, value: field["passive_base"] + bonus }
  end

  # The values the table gives (the level), « Niveau 3 »
  def combat_table_values(character)
    character.sheet_fields.select { |field| field["from_table"] }.filter_map do |field|
      value = character.sheet[field["key"]]
      "#{field['label']} #{value}" if value.present?
    end
  end
end
