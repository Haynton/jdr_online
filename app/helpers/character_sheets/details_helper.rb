# The Details step (character_sheets/sections/_split): its fields in three bands, the alignment picked in a table of two
# axes (character_sheets/fields/_grid_choice, grid_choice_controller.js), the long texts with the questions of their
# help
module CharacterSheets
  module DetailsHelper
    # A cell of the table of the alignment: the tile of the choices of a class (ClassChoicesHelper::TILE_CLASSES),
    # lower, its name on up to two lines
    GRID_TILE_CLASSES = %w[
      group/tile flex min-h-11 min-w-0 cursor-pointer items-center gap-2 rounded-[10px] border border-line bg-surface
      px-2 py-1.5 text-left transition-colors hover:border-field-line has-checked:border-chosen-line sm:px-2.5
      has-checked:bg-primary-soft has-focus-visible:outline-2 has-focus-visible:outline-offset-2
      has-focus-visible:outline-focus-ring
    ].join(" ").freeze
    # A language to pick, at the look of the filter pills (FILTER_PILL_CLASSES): a real box under its label
    PICK_PILL_CLASSES = %w[
      inline-flex h-8 shrink-0 cursor-pointer items-center rounded-full border border-line px-3 text-[13px]
      font-medium text-ink transition-colors hover:bg-surface-raised
      has-checked:border-primary-soft-ink/50 has-checked:bg-primary-soft has-checked:text-primary-soft-ink
      has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
      has-disabled:cursor-not-allowed has-disabled:opacity-45 has-disabled:hover:bg-transparent
    ].join(" ").freeze
    # A language always known (the Common tongue): ticked, never clickable
    # The gold diamond of a chip (character_sheets/fields/_picks with diamonds), full once ticked
    PICK_DIAMOND_CLASSES = "size-2.5 shrink-0 rotate-45 rounded-[2px] border border-brass " \
                           "group-has-checked/pick:bg-brass".freeze
    GRANTED_PILL_CLASSES = "inline-flex h-8 shrink-0 items-center gap-1.5 rounded-full bg-field px-3 text-[13px] " \
                           "font-medium text-ink".freeze
    # The long texts kept low (decision: the three side by side fit in the screen with the bands above)
    GUIDED_TEXT_AREA_CLASSES = "h-32 min-h-24".freeze

    # A list of picks with a count (the languages): once count are ticked, the others are disabled
    # (pick_limit_controller.js), as in the other limited choices
    def picks_limit_data(field)
      return {} unless field["count"]

      { controller: "pick-limit", action: "change->pick-limit#count", pick_limit_allowed_value: field["count"] }
    end

    def picks_box_data(field)
      field["count"] ? { pick_limit_target: "box" } : {}
    end

    # { choices: the tables and picks, shorts: what holds on one line (a short text, a list, a number), texts: the
    # long texts }, in the order of the template
    def details_bands(fields)
      bands = fields.group_by do |field|
        next :texts if sheet_flow_group(field) == :texts
        next :shorts if FieldTypes.of(field).form_flow_group(field) == :lists && !field["grid"]

        :choices
      end
      { choices: [], shorts: [], texts: [] }.merge(bands)
    end

    # A long text under its label and its questions, which screen readers read with it
    def sheet_guided_text_area(character, field)
      options = sheet_control_options(character, field)
      described_by = [("#{sheet_field_id(field)}_hint" if field["help"]), options.dig(:aria, :describedby)].compact
      options[:aria] = options[:aria].merge(describedby: described_by.join(" ").presence).compact
      text_area_tag(sheet_field_name(field), sheet_field_value(character, field),
                    options.merge(class: "#{FieldsHelper::TEXTAREA_CLASSES} #{GUIDED_TEXT_AREA_CLASSES}", rows: 5))
    end
  end
end
