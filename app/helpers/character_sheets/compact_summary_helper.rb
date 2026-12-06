# The last step of the creation as a compact character sheet on one screen (character_sheets/summary/_compact,
# decision of 28 November, after two refused attempts: the steps replayed in tabs, then the hero alone): the identity
# and the key numbers on top, then three columns: the abilities with their saving throws, the skills, then the attacks,
# the spells, the feats and the equipment. No frame around it, no « Modifier » per block (the rail leads to the steps).
# Read from the template and the values the steps already work out: nothing written for one game
module CharacterSheets
  module CompactSummaryHelper
    SCOPE = "character_sheets.compact_summary".freeze
    TITLE_CLASSES = "text-[11px] font-bold tracking-[0.14em] text-brass uppercase".freeze
    # A key number (points de vie, CA...): large, its name in small capitals under it, without a box. Also the panels
    # « Ma fiche » and « Sorts » of the game room (decision of 1 December)
    NUMBER_LABEL_CLASSES = "text-[9px] font-bold tracking-[0.1em] text-muted uppercase".freeze
    NUMBER_VALUE_CLASSES = "text-2xl leading-tight font-extrabold tabular-nums".freeze
    # A small diamond before a saving throw or a skill: filled in gold when proficient
    DIAMOND_CLASSES = {
      true => "size-[7px] shrink-0 rotate-45 rounded-[1px] border-[1.5px] border-brass bg-brass",
      false => "size-[7px] shrink-0 rotate-45 rounded-[1px] border-[1.5px] border-field-line"
    }.freeze
    ROW_CLASSES = "flex h-7 items-center gap-2 border-b border-line text-[13px]".freeze
    # A line of a panel of the game room that opens its details (summary/_entry_details, look: :row): the whole line
    # is the button, a thin line under it, its name in gold on hover (no info icon, decision of 1 December)
    ENTRY_ROW_LAYOUT_CLASSES = "min-h-9 w-full items-baseline gap-2 border-b border-line py-2 text-left " \
                               "text-[13px]".freeze
    ENTRY_ROW_TEXT_CLASSES = "flex #{ENTRY_ROW_LAYOUT_CLASSES}".freeze
    # Shown by the CSS once scripts run (scripted:), not by its controller: a part drawn again by morphing keeps it
    ENTRY_ROW_CLASSES = "hidden scripted:flex #{ENTRY_ROW_LAYOUT_CLASSES} cursor-pointer " \
                        "[&:hover>span:first-child]:text-brass " \
                        "focus-visible:outline-2 focus-visible:outline-offset-2 " \
                        "focus-visible:outline-focus-ring".freeze

    # Under the name: the options that shape the character and its level, then the other lists that describe it (its
    # size, its alignment, its languages)
    def compact_identity_lines(character)
      level = t("#{SCOPE}.level", level: character.current_level) if character.levels_up?
      [[character_card_choices(character).presence, level].compact.join(" · "),
       compact_describing_choices(character).join(" · ")].compact_blank
    end

    # The abilities with the bonus of the section that has one per ability (the saving throws), nil without one
    def compact_abilities(character)
      _section, saves = own_tile_bonus_section(own_bonus_sections(character), character.game_table.ability_fields)
      character.game_table.ability_fields.map { |field| [field, saves.to_h[field["key"]]] }
    end

    # The other sections of bonuses (the skills), by the section of the template
    def compact_skill_sections(character)
      sections = own_bonus_sections(character)
      save_section, = own_tile_bonus_section(sections, character.game_table.ability_fields)
      sections.except(save_section)
    end

    # Two columns read from top to bottom: as many rows as half the fields
    def compact_skill_rows_style(fields)
      "grid-template-rows: repeat(#{(fields.size / 2.0).ceil}, auto)"
    end

    def compact_diamond_classes(proficient)
      DIAMOND_CLASSES.fetch(proficient)
    end

    # The step that chooses the spells, its label the title of the spells (in the words of the template)
    def compact_spells_step(character)
      character.creation_steps.summary_blocks.find do |step|
        step.behaviors.any?(CreationStepBehaviors::ChoosesSpells)
      end
    end

    # The values no other part of the sheet shows (the save DC of the spells; the numbers of a template without
    # abilities, as « Force 12 » in the cosmic horror), [label, text] by section, the empty ones left out: those of the
    # step that chooses the spells under « spells », the others by their section
    def compact_other_values(character, computed)
      band_keys = compact_band_keys(character)
      spells_step = compact_spells_step(character)
      values = Hash.new { |hash, key| hash[key] = [] }
      character.creation_steps.summary_blocks.each do |step|
        step.fields.select { |field| compact_other_value?(character, field, band_keys) }.each do |field|
          text = summary_value(character, field, computed)
          values[step == spells_step ? :spells : field["section"]] << [field["label"], text] unless text == "—"
        end
      end
      values
    end

    # The long texts the template shows on the summary (in_summary: the notes of « Plateau libre »), [label, text]
    # each; an empty one is left out
    def compact_summary_texts(character)
      summary_texts(character, character.sheet_fields.select { |field| field["in_summary"] })
    end

    # The fighting style picked, nil without one
    def compact_fighting_style(character)
      character.weapon_mastery_choices.fighting_styles.find { |style| style.key == character.fighting_style }
    end

    # The feats it took, each once with how many times (« Amélioration de caractéristique (×6) »)
    def compact_feat_names(character)
      character.origin_feats_taken.map { |feat, _entry, _source| feat.name }.tally.map do |name, count|
        count > 1 ? t("#{SCOPE}.feat_count", name: name, count: count) : name
      end
    end

    # What it will wear and hold, then the rest in a few words: how many other items, magic items, the gold
    def compact_equipment(character)
      worn, carried = character.starting_inventory.partition(&:equipped)
      gold = CharacterSheets::StartingEquipment.new(character).gold
      magic_count = character.higher_level_equipment_tier ? starting_magic_item_names(character).size : 0
      rest = [(t("#{SCOPE}.items", count: carried.size) if carried.any?),
              (t("#{SCOPE}.magic_items", count: magic_count) if magic_count.positive?),
              (t("#{SCOPE}.gold", count: gold) if gold.positive?)].compact
      [worn.map { |item| compact_item_name(item) }, rest]
    end

    private

    def compact_band_keys(character)
      worked_out_steps = character.creation_steps.summary_blocks.select(&:summary_only)
      worked_out_steps.flat_map(&:fields).select { |field| summary_group(field) == :boxes }.pluck("key")
    end

    # A value of the sheet no other part of the compact sheet shows: not an ability nor a bonus (their columns), not
    # an option that shapes the character nor a list that describes it (the lines under the name), not a number of
    # the band, not a long text, nothing internal and nothing the sheet does not ask
    def compact_other_value?(character, field, band_keys)
      return false if field["internal"] || field["effects"].present? || field["from_table"]
      return false if band_keys.include?(field["key"]) || %w[ability bonus].include?(field["type"])
      return false if FieldTypes.of(field).describes_character?(field)

      %i[facts boxes].include?(summary_group(field)) && FieldTypes.of(field).asked_on?(field, character.sheet)
    end

    def compact_describing_choices(character)
      character.sheet_fields.filter_map do |field|
        type = FieldTypes.of(field)
        value = character.sheet[field["key"]]
        next unless value.present? && type.describes_character?(field) && compact_list?(type, field)

        type.summary_text(value, field)
      end
    end

    # A list to pick in (the size, the alignment) or several options (the languages): read without its label. A text
    # typed (the age, the history) would need its own
    def compact_list?(type, field)
      type.list_choices(field).present? || type.wide_in_summary?
    end

    def compact_item_name(item)
      return item.name if item.quantity <= 1

      t("#{CharacterSheets::EquipmentChoicesHelper::SCOPE}.item_count", count: item.quantity, name: item.name)
    end
  end
end
