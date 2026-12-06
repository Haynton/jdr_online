# The panels of a player's sheet in the game room (decision of 26 November: every piece of information of the sheet
# has its panel, the whole sheet is only opened to change it): « Ma fiche » (the values of a fight, the abilities),
# « Compétences » (every bonus row), « Inventaire », « Sorts » and « Détails » (everything else the sheet shows)
module PlayerSheetPanelsHelper
  # The places of the room whose fields « Détails » leaves out, shown already: the gold box and the values beside it
  # in « Ma fiche » (quick_stat), those at the top of « Sorts » (spell_stat), GameRoomPlaces
  PLACES_SHOWN_ELSEWHERE = %w[defense quick_stat spell_stat].freeze
  # « −1 » beside an item of the inventory: a small button with its border, the text says what it does (decision: a
  # bare − without a border read as an empty value). line on surface; muted on surface 9.25 and 4.6 or more
  # A line of a list of items (the panel « Objets », an inventory): its name and its button centred on one line, a thin
  # line under it but the last (decision of Anthony, 5 December: « compliqué de voir quel bouton est en face de quelle
  # ligne »). No background on hover: the muted line of its damage would fall under 4.5 on surface-raised
  ITEM_ROW_CLASSES = "flex items-center justify-between gap-3 border-b border-line py-2 last:border-b-0".freeze

  TAKE_ONE_BUTTON_CLASSES = %w[
    inline-flex h-7 min-w-10 cursor-pointer items-center justify-center rounded-md border border-line px-2 text-xs
    font-semibold text-muted tabular-nums transition-colors hover:border-field-line hover:bg-surface-raised
    hover:text-ink focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The column of the switches « Équipé » of the inventory, and its heading: wide enough for the heading in either
  # language (« ÉQUIPÉ », « EQUIPPED »)
  EQUIP_COLUMN_CLASSES = "w-14 shrink-0".freeze
  # A yes or no granted in play (the inspiration, game_rooms/vitals/_switch): a pill, gold when it is on, like the
  # badge of the game master (ink on primary-soft 12 and more; primary-soft-ink on it 6 and more)
  PLAY_SWITCH_CLASSES = %w[
    inline-flex h-7 cursor-pointer items-center rounded-full border border-line px-3 text-xs font-semibold text-muted
    transition-colors hover:bg-surface-raised hover:text-ink aria-pressed:border-transparent
    aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink aria-pressed:ring-1
    aria-pressed:ring-primary-soft-ink/50 aria-pressed:ring-inset
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The groups of the summary sheet « Détails » leaves out: the abilities (« Ma fiche »), the bonus rows
  # (« Compétences »), and the long texts (appearance, story: Anthony's request, too long for a narrow panel and of
  # little use during the game; they are read and changed in « Modifier ma fiche »)
  GROUPS_LEFT_OUT_OF_DETAILS = %i[tiles rows texts].freeze

  # Each with its short label (the abbreviation of the template, else its label), its label and its value; none for a
  # value the character has not (the spell save DC of a class without spells). Its id lets the server send it again
  # (the speed, when the weight carried changes: game_tables/character_vitals/_streams); slowed: the character carries
  # too much (CharacterEncumbrance), its box says so
  # The fields of a place of the room (GameRoomPlaces: quick_stat, the values a player looks at in a fight beside the
  # armour class of « Ma fiche »; spell_stat, those of a caster at the top of « Sorts », with the spell slots), or
  # those of these keys (the speed sent again when the weight carried changes)
  def own_quick_stats(character, computed, place: "quick_stat", keys: nil)
    fields = character.sheet_fields
    fields = keys ? fields.select { |field| keys.include?(field["key"]) } : GameRoomPlaces.fields(fields, place)
    fields.filter_map { |field| quick_or_passive_stat(character, field, computed) }
  end

  # The values of « En jeu » beside the armour class: its level and the other values the table sets (from_table,
  # decision of Anthony, 5 December: « le niveau doit être dans le récap en jeu aussi »), then those of a fight
  def own_play_stats(character, computed)
    own_table_stats(character, computed) + own_quick_stats(character, computed)
  end

  # Its level and the other values the table sets (from_table), also at the top of the window the game master opens
  # (CombatQuickSheetHelper#game_master_play_stats)
  def own_table_stats(character, computed)
    table_fields = character.sheet_fields.select { |field| field["from_table"] }
    table_fields.filter_map { |field| own_quick_stat(character, field, computed) }
  end

  def own_quick_stat(character, field, computed)
    value = own_stat_value(character, field, computed)
    return if value.blank? || value == "—"

    { short_label: field["abbreviation"] || field["label"], label: field["label"], value: value,
      id: "character-#{character.id}-stat-#{field['key']}", slowed: character.encumbered_value_of(field).present? }
  end

  # A weight carried in the numbers of the page: « 42,5 », « 105 » (game_rooms/panels/_carried_weight)
  def carried_weight_text(weight)
    number_with_precision(weight, precision: 1, strip_insignificant_zeros: true)
  end

  # The bonus fields of a sheet (saving throws, skills), by the section of the template: the panel « Compétences »
  def own_bonus_sections(character)
    character.sheet_fields.select { |field| field["type"] == "bonus" }.group_by { |field| field["section"] }
  end

  # The section with one bonus per ability (the saving throws) also goes into the tiles of the abilities: its label
  # and its fields by ability key, nil when the template has none
  def own_tile_bonus_section(bonus_sections, ability_fields)
    ability_keys = ability_fields.pluck("key").sort
    section, fields = bonus_sections.find { |_, candidates| candidates.pluck("based_on").sort == ability_keys }
    [section, fields.index_by { |field| field["based_on"] }] if section
  end

  # A bonus field ticked on the sheet: the character is proficient in it
  def own_ticked?(character, field)
    FieldTypes::Bonus.proficient?(character.sheet.to_h[field["key"]])
  end

  # The values of the game kept with the inventory (the gold): those of the step that chooses the equipment, as on
  # the summary sheet (summary_play_fields); none for a template without that step
  def own_inventory_play_fields(character)
    step = character.creation_steps.summary_blocks.find do |candidate|
      candidate.behaviors.any?(CreationStepBehaviors::ChoosesEquipment)
    end
    step ? summary_play_fields(character, step) : []
  end

  # The « −1 » of a line of the inventory takes one away without a question; the last one removes the line, asked first
  # in the confirmation window (in red). Its bin (whole) takes the whole item away, always asked, counting them
  def own_inventory_removal_form_data(item, whole: false)
    return {} if item.quantity > 1 && !whole

    key = item.quantity > 1 ? :remove_whole_confirm : :remove_confirm
    { turbo_confirm: t(key, scope: "game_rooms.panels.inventory", name: item.name, count: item.quantity),
      confirm_button: t("game_rooms.panels.inventory.remove"), confirm_variant: "danger" }
  end

  # A value kept with the inventory that an amount may be taken out of (the gold pieces spent): a number, while the
  # character has some (GameTables::InventoryValuesController checks the same)
  def own_removable_value?(character, field)
    field["type"] == "number" && character.sheet.to_h[field["key"]].to_i.positive?
  end

  # « Changer mes sorts »: a character whose class has spells to choose (GameTables::SpellChoicesController checks
  # the same)
  def own_spells_changeable?(character)
    character.complete? && character.spell_choices_by_class.any? { |choices| choices.groups.any? }
  end

  # Everything else the summary sheet shows, by section, in the groups of the summary sheet (the panel « Détails »):
  # nothing short of the sheet is missing from the panels, whatever the template (the long texts are in « Modifier ma
  # fiche », GROUPS_LEFT_OUT_OF_DETAILS). Left out, shown by another panel: the
  # choices under the name (lists whose options have effects), the values of « Ma fiche » and « Sorts » and what fills
  # them (initial_from: the worked out armour class and hit points), the abilities, the bonus rows; the equipment and
  # the spells (behaviours of their steps, not fields)
  def own_detail_sections(character)
    shown_elsewhere = own_keys_shown_elsewhere(character)
    fields = own_sheet_fields_shown(character).reject do |field|
      shown_elsewhere.include?(field["key"]) || field["effects"].present?
    end
    fields.group_by { |field| field["section"] }
          .reject { |_, section_fields| summary_section_empty?(character, section_fields) }
          .transform_values { |section_fields| own_detail_groups(character, section_fields) }
          .reject { |_, groups| groups.empty? }
  end

  private

  def own_stat_value(character, field, computed)
    return format_computed_value(computed[:values][field["key"]]) unless FieldTypes.of(field).stored?

    value = character.encumbered_value_of(field) || character.sheet.to_h[field["key"]]
    FieldTypes.of(field).summary_text(value, field) unless value.nil?
  end

  # The fields of the summary sheet; the values the table gives (the level) with the first section, as in the
  # header of the sheet (summary_table_fields)
  def own_sheet_fields_shown(character)
    step_fields = character.creation_steps.summary_blocks.flat_map(&:fields)
    first_section = step_fields.first&.dig("section")
    step_fields + summary_table_fields(character).map { |field| field.merge("section" => first_section) }
  end

  def own_keys_shown_elsewhere(character)
    shown = character.sheet_fields.select do |field|
      field["receives_damage"] || Array(field["game_room"]).intersect?(PLACES_SHOWN_ELSEWHERE)
    end
    shown.pluck("key") + shown.filter_map { |field| field["initial_from"] }
  end

  # The long texts the template marks in_summary come back (the notes of « Plateau libre »)
  def own_detail_groups(character, fields)
    groups = summary_groups(fields, character.sheet).to_h
    texts_in_summary = groups[:texts].to_a.select { |field| field["in_summary"] }
    shown = groups.except(*GROUPS_LEFT_OUT_OF_DETAILS)
    texts_in_summary.any? ? shown.merge(texts: texts_in_summary) : shown
  end
end
