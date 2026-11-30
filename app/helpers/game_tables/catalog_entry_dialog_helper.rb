# The window of a spell or an item of the catalog of a table, over the step "Spells and items", like the window of a
# field in the template editor: a line of the list loads its form into the frame of the window
# (game_tables/catalogs/_dialog), which frame_dialog_controller.js opens once it has arrived. Opened directly, or
# without JavaScript, the address of the form stays a whole page
module GameTables
  module CatalogEntryDialogHelper
    FRAME = "catalog_entry_dialog".freeze
    PICKER_FRAME = "catalog_picker_dialog".freeze
    # Where a value sits in the window, a grid of 6 columns once it is 576 px wide (decision: the layout of a sheet,
    # made for a narrow column, left half the window empty): lists and short texts three per line, switches two per
    # line, long texts and check boxes across (their options on 4 columns), a short group of boxes (V, S, M) on two
    # columns, leaving room beside it. The attacks of an NPC keep 24 px above them (decision: right under a row of
    # boxes, 16 px looked cramped). Across is the whole row (col-span-full), whatever the grid: the window of an NPC
    # puts four lists on a line in a grid of 8 (decision of 30 November: five cut « Chaotique neutre » and broke the
    # labels on two lines)
    CELL_CLASSES = {
      lists: "@xl:col-span-2", boxes: "@xl:col-span-2", switches: "@xl:col-span-3", texts: "col-span-full",
      attacks: "mt-2 col-span-full"
    }.freeze
    # A short group of boxes (V, S, M) on one line beside the lists, as high as a field, its boxes 24 px apart
    SHORT_PICKS_CELL_CLASSES = "@xl:col-span-2 [&_fieldset>div]:flex [&_fieldset>div]:min-h-10 " \
                               "[&_fieldset>div]:items-center [&_fieldset>div]:gap-x-6".freeze
    PICKS_CELL_CLASSES = "col-span-full".freeze
    SHORT_PICKS_COUNT = 4
    # Boxes that follow each other share one cell, side by side 12 px apart (decision: the weight and the value of an
    # item on one line, beside its category), two thirds of the grid
    BOX_RUN_CLASSES = "flex flex-wrap items-start gap-3 @xl:col-span-4".freeze
    # A section of boxes only (the abilities of an NPC) takes the whole width of the window, its small tiles six on a
    # line (decision of 30 November, the abilities of the summary: two rows of large tiles before), three from 448 px,
    # two on a phone (three left no room for the score between its "−" and "+")
    BOX_SECTION_CLASSES = "col-span-full grid grid-cols-2 gap-2 @md:grid-cols-3 @xl:grid-cols-6 [&>*]:w-full!".freeze

    # Into the window, never prefetched (an answer laid out for the window must not be reused for the whole page)
    def catalog_entry_dialog_link_data
      { turbo_frame: FRAME, turbo_prefetch: false }
    end

    def catalog_entry_in_dialog?
      turbo_frame_request_id == FRAME
    end

    # The whole catalog, in its own window, which stays open while entries are picked
    def catalog_picker_link_data
      { turbo_frame: PICKER_FRAME, turbo_prefetch: false }
    end

    def catalog_picker_in_dialog?
      turbo_frame_request_id == PICKER_FRAME
    end

    # The values the window shows: every field the template of the table declares for the kind (the same fields that
    # check the entry once saved, CatalogEntry.declared_fields), but those never shown (internal)
    def catalog_entry_shown_fields(game_table, kind)
      column = CatalogEntry::PROPERTY_FIELDS_COLUMNS[kind]
      fields = column ? CatalogEntry.declared_fields(game_table, column).to_a : []
      fields.reject { |field| field["internal"] }
    end

    # The cells of a section: [classes, fields], each field in its own cell, but boxes that follow each other together,
    # across the window when the section has nothing else
    def catalog_entry_cells(section_fields)
      runs = section_fields.slice_when { |before, after| !(boxed_cell?(before) && boxed_cell?(after)) }.to_a
      return [[BOX_SECTION_CLASSES, runs.first]] if runs.one? && runs.first.size > 1

      runs.map do |fields|
        fields.size > 1 ? [BOX_RUN_CLASSES, fields] : [catalog_entry_cell_classes(fields.first), fields]
      end
    end

    def boxed_cell?(field)
      catalog_flow_group(field) == :boxes
    end

    # Its place in the grid of the window: as on a sheet, but a number is a field beside the lists
    # (FieldTypes::Base#form_flow_group)
    def catalog_flow_group(field)
      FieldTypes.of(field).form_flow_group(field)
    end

    # Its look in the window: a number with its "−" and "+" inside its field (FieldTypes::Base#form_partial_for)
    def catalog_field_partial(field)
      FieldTypes.of(field).form_partial_for(field)
    end

    def catalog_entry_cell_classes(field)
      group = catalog_flow_group(field)
      return CELL_CLASSES.fetch(group, PICKS_CELL_CLASSES) unless group == :picks

      short_picks?(field) ? SHORT_PICKS_CELL_CLASSES : PICKS_CELL_CLASSES
    end

    # The fields by the section the template gives them ("Level and school", "Casting"...), in the order they first
    # come: [section, fields]; a field without a section in a group without a title. In a section, the fields by kind
    # of input (the lists and short texts, the boxes, the check boxes, the long texts, then the switches together), in
    # the order of the template within each kind: the switches side by side, wherever the template puts them. A short
    # group of boxes goes with the lists, in the order of the template (the components, then their material)
    def catalog_entry_sections(fields)
      fields.group_by { |field| field["section"] }.map do |section, section_fields|
        [section, section_fields.sort_by.with_index { |field, index| [catalog_group_rank(field), index] }]
      end
    end

    def catalog_group_rank(field)
      groups = CharacterSheets::LayoutHelper::FLOW_GROUPS
      group = short_picks?(field) ? :lists : catalog_flow_group(field)
      groups.index(group) || groups.size
    end

    def short_picks?(field)
      catalog_flow_group(field) == :picks && field["options"].to_a.size <= SHORT_PICKS_COUNT
    end

    # The table's own entry changes the original of its template (same key): "Changed"; one of its own: "Added"
    def catalog_entry_origin(game_table, entry)
      return if entry.new_record? || entry.game_table_id.nil?

      template_has_key = CatalogEntry.exists?(sheet_template_id: game_table.sheet_template_id, kind: entry.kind,
                                              key: entry.key)
      template_has_key ? :changed : :added
    end
  end
end
