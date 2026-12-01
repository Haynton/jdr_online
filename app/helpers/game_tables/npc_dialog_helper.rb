# The step "NPCs and enemies" of a table: its list (game_tables/casts/edit), the window of one NPC (its sheet, to see
# and to change: game_tables/npcs) and the window of the bestiary (the creatures of the catalog the table offers, each
# added in one click: game_tables/bestiaries). Like the window of a catalog entry, a link loads its page into the frame
# of its window, which frame_dialog_controller.js opens once it has arrived; opened directly, or without JavaScript,
# each address stays a whole page
module GameTables
  module NpcDialogHelper
    NPC_FRAME = "npc_dialog".freeze
    BESTIARY_FRAME = "bestiary_dialog".freeze

    # Into its window, never prefetched (an answer laid out for the window must not be reused for the whole page)
    def npc_dialog_link_data
      { turbo_frame: NPC_FRAME, turbo_prefetch: false }
    end

    def bestiary_dialog_link_data
      { turbo_frame: BESTIARY_FRAME, turbo_prefetch: false }
    end

    def npc_in_dialog?
      turbo_frame_request_id == NPC_FRAME
    end

    def bestiary_in_dialog?
      turbo_frame_request_id == BESTIARY_FRAME
    end

    # "Enemy · CR 1/4 · AC 15 · HP 10": what it is, then the values the template lists (listed: true), by their
    # abbreviation
    def npc_facts(game_table, npc)
      [t("game_tables.npcs.kinds.#{npc.kind}"), *listed_values(game_table, npc.sheet)].join(" · ")
    end

    # "CR 1/4 · AC 15 · HP 10" for a creature of the bestiary
    def creature_facts(game_table, creature)
      listed_values(game_table, creature.properties).join(" · ")
    end

    # The creatures by the first list the template shows in the list of NPCs (the challenge rating), in the order of
    # its options, then by name; one group without a title for a template that lists none
    def bestiary_groups(game_table, creatures)
      field = listed_fields(game_table).find { |candidate| candidate["options"] }
      sorted = creatures.sort_by { |creature| I18n.transliterate(creature.name).downcase }
      return [[nil, sorted]] unless field

      groups = sorted.group_by { |creature| creature.properties[field["key"]] }
      groups.sort_by { |value, _group| option_rank(field, value) }
            .map { |value, group| ["#{field_short_name(field)} #{value}", group] }
    end

    # The values the window of an NPC shows: every field of the NPC sheet of the table, but those never shown
    def game_table_npc_fields(game_table)
      game_table.npc_sheet_fields.reject { |field| field["internal"] }
    end

    # The NPCs and enemies of a table in two groups with their titles (decision of 30 November), in the panel of the
    # game room and on « Préparer ma campagne »: the characters one of a kind first (a named NPC, a boss, a
    # companion), then those put as copies. An empty group is left out
    def npc_groups(npcs)
      one_of_a_kind, copies = npcs.partition(&:one_of_a_kind?)
      [[t("game_tables.npcs.groups.one_of_a_kind"), one_of_a_kind], [t("game_tables.npcs.groups.copies"), copies]]
        .reject { |_title, group| group.empty? }
    end

    # The long texts still empty of a section (the reactions of a goblin): each waits behind its button at the foot of
    # the section (game_tables/npcs/_form); never one refused, shown with its error
    def npc_folded_fields(npc, section_fields)
      section_fields.select do |field|
        catalog_flow_group(field) == :texts && npc.sheet[field["key"]].blank? && sheet_field_error(npc, field).blank?
      end
    end

    # The values of the window sit on lines that wrap (decision of 30 November: in a grid of four, the fifth value of
    # the combat stood alone on its line). Each takes its room by its look and grows to fill its line: a number
    # 128 px at least (its "−" and "+" around two digits), a list or a short text 160 px; the rest across
    NPC_CELL_CLASSES = {
      number: "min-w-0 grow basis-32", list: "min-w-0 grow basis-40", across: "min-w-0 basis-full"
    }.freeze

    # A cell of the lines; a folded one hidden as the page opens, found by its key when its button opens it
    # (folded_fields_controller.js)
    def npc_cell_attributes(folded_fields, cell_classes, cell_fields)
      field = cell_fields.first
      classes = npc_cell_classes(cell_classes, cell_fields)
      return { class: classes } unless folded_fields.include?(field)

      { class: "#{classes} scripted:hidden", data: { folded_fields_target: "field", key: field["key"] } }
    end

    # Tiles together (the abilities) keep their own grid, across the window
    def npc_cell_classes(cell_classes, cell_fields)
      field = cell_fields.first
      return "#{cell_classes} #{NPC_CELL_CLASSES[:across]}" if cell_fields.size > 1 || boxed_cell?(field)
      return NPC_CELL_CLASSES[:across] unless catalog_flow_group(field) == :lists

      numeric = catalog_field_partial(field) == FieldTypes::Number::FORM_PARTIAL
      NPC_CELL_CLASSES.fetch(numeric ? :number : :list)
    end

    # The buttons of the folded fields, under the others, or alone under the title when every field waits
    def npc_folded_openers_classes(folded_fields, section_fields)
      spacing = folded_fields.size == section_fields.size ? "" : "mt-3"
      "hidden flex-wrap gap-2 scripted:flex #{spacing}"
    end

    # The picture already stored of a new NPC: the one of the line its crown copies. A file refused with the rest of the
    # form is not stored: the frame comes back empty
    def new_npc_picture_url(npc)
      return unless npc.avatar.attached? && npc.avatar.blob.persisted?

      rails_blob_path(npc.avatar.blob, only_path: true)
    end

    # « Nouveau PNJ ou ennemi », or « Nouveau personnage unique » when it is made from the crown of a line put as copies
    def new_npc_window_title(copied_npc)
      t(copied_npc ? "game_tables.npcs.window.new_one_of_a_kind" : "game_tables.npcs.window.new")
    end

    # The two tiles of « Sur le plateau » (game_tables/npcs/_on_the_board): copies, or one character
    def npc_board_presence_choices
      [
        { value: false, icon: "shared/icons/users_round", title: t("game_tables.npcs.form.copies"),
          description: t("game_tables.npcs.form.copies_hint") },
        { value: true, icon: "shared/icons/crown", title: t("game_tables.npcs.form.one_character"),
          description: t("game_tables.npcs.form.one_character_hint") }
      ]
    end

    def npc_kind_choices
      Character::GAME_MASTER_KINDS.map { |kind| [t("game_tables.npcs.kinds.#{kind}"), kind] }
    end

    private

    def listed_fields(game_table)
      game_table.npc_sheet_fields.select { |field| field["listed"] }
    end

    def listed_values(game_table, values)
      listed_fields(game_table).filter_map do |field|
        text = FieldTypes.of(field).summary_text(values[field["key"]], field)
        "#{field_short_name(field)} #{text}" if text.present?
      end
    end

    # CR, AC, HP: the abbreviation of a field, or its label
    def field_short_name(field)
      field["abbreviation"] || field["label"]
    end

    # A value out of the options of the list comes last
    def option_rank(field, value)
      field["options"].index(value) || field["options"].size
    end
  end
end
