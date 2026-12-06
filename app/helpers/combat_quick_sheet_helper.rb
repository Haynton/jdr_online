# The quick sheet of a fighter in the strip of the fighters, for the game master (game_rooms/_combat_sheet), and the
# panel « Ma fiche » of a player: what shows under its name and beside its gold box, read in the fields its template
# places there (GameRoomPlaces), never found by their keys
module CombatQuickSheetHelper
  # What opens the sheet of a fighter for the game master (its portrait, its picture on the card of the turn, its line
  # « Hors combat » or in the window of the fighters): its window, loaded into its frame by combat_strip_controller.js
  # (decisions of Anthony, 5 December: no quick sheet in between). A creature: the window of an NPC, in its tabs
  # « En jeu », « Inventaire » and « Fiche » (game_tables/npcs/_window_tabs). A player's character: the window of the
  # character (game_tables/character_sheets/_window), but on its turn, its quick sheet, which holds the blocks of the
  # turn (decision of Anthony, 5 December: « garder le panneau de tour »)
  def combat_sheet_opener_attributes(game_room, group)
    fighter = group.fighters.first
    return { aria: { expanded: false, controls: "combat-sheet-#{group.key}" } } if combat_quick_sheet?(game_room, group)

    url, frame = combat_window_of(game_room, fighter, group)
    { aria: { haspopup: "dialog" }, data: { window_url: url, window_frame: frame } }
  end

  def combat_window_of(game_room, fighter, group)
    if fighter.side == :player
      return [game_table_character_sheet_path(game_room.game_table, fighter.character), GameRoomHelper::SHEET_FRAME]
    end

    [edit_game_table_npc_path(game_room.game_table, fighter.character, place: group.key),
     GameTables::NpcDialogHelper::NPC_FRAME]
  end

  # Only a player's character on its turn keeps a quick sheet in the strip, the panel of its turn: anything else opens
  # its window
  def combat_quick_sheet?(game_room, group)
    group.fighters.first.side == :player && turn_sheet?(game_room, group)
  end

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

  # The values of « En jeu » in the window of a player's character opened by the game master
  # (game_tables/character_sheets/_in_play): its level and the other values the table sets, then those of its quick
  # sheet
  def game_master_play_stats(character, computed)
    own_table_stats(character, computed) + combat_player_stats(character, computed)
  end

  # A value placed by the template (PlayerSheetPanelsHelper#own_quick_stats): a bonus with a passive base (the
  # perception) as its passive score, any other as it is
  def quick_or_passive_stat(character, field, computed)
    field["passive_base"] ? combat_passive_stat(field, computed) : own_quick_stat(character, field, computed)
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
