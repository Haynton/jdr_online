# The choices of the first step of the creation of a table: rows of tiles for the covers (filtered by theme)
# and the sheet templates (game_tables/_choice_row, game_tables/_details_form)
module GameTableChoicesHelper
  # A choice drawn as a tile: its radio button is hidden from sight but still focused and read (sr-only, peer),
  # the tile right after it shows the state: gold outline when chosen, focus outline from the keyboard,
  # red outline once refused. The chosen tile keeps its gold outline under the mouse and after a refusal
  # (hover and aria-invalid come later in the CSS: without the last two classes, they won)
  CHOICE_TILE_CLASSES = %w[
    block h-full cursor-pointer overflow-hidden rounded-xl bg-surface ring-1 ring-line transition-shadow
    hover:ring-field-line peer-checked:ring-2 peer-checked:ring-chosen-line
    peer-focus-visible:outline-2 peer-focus-visible:outline-offset-2 peer-focus-visible:outline-focus-ring
    peer-aria-invalid:ring-error-ink
    peer-checked:hover:ring-chosen-line peer-checked:peer-aria-invalid:ring-chosen-line
  ].join(" ").freeze

  # A sheet template: the tile of a choice, chosen in the art deco of our art direction, a thin gold outline, its
  # diamond drawn beside it (game_tables/_deco_choice_marks), no check. No shadow: cut by the row that
  # scrolls, it made a black band under the card
  TEMPLATE_TILE_CLASSES = %w[
    block h-full cursor-pointer overflow-hidden rounded-xl bg-surface ring-1 ring-line transition-shadow
    hover:ring-field-line peer-checked:ring-chosen-line
    peer-focus-visible:outline-2 peer-focus-visible:outline-offset-4 peer-focus-visible:outline-focus-ring
    peer-aria-invalid:ring-error-ink peer-checked:hover:ring-chosen-line peer-checked:peer-aria-invalid:ring-chosen-line
  ].join(" ").freeze

  # The check in the corner of the chosen tile: a sibling of the radio button too, shown once it is checked
  CHOICE_CHECK_CLASSES = %w[
    pointer-events-none absolute top-2 right-2 hidden size-6 items-center justify-center rounded-full
    bg-brass text-page peer-checked:flex
  ].join(" ").freeze

  # The card that leads to the template builder, first of the row of templates: drawn like the empty spots of
  # "My tables" (dashed border), not as a choice
  CREATE_TEMPLATE_CARD_CLASSES = %w[
    flex h-full min-h-52 flex-col items-center justify-center gap-2 rounded-xl border border-dashed border-field-line
    bg-surface p-4 text-center text-ink transition-colors hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  # Where the sheet templates come from: those of the app, those of the game master (decision of 29 November; the
  # templates shared by other game masters do not exist yet). No pills while only one of them is offered
  def sheet_template_filters(sheet_templates)
    origins = sheet_templates.map { |sheet_template| template_choice_origin(sheet_template) }.uniq
    return [] if origins.size < 2

    %w[base mine].map do |origin|
      { group: "origin", value: origin, label: t("game_tables.details_form.template_origins.#{origin}") }
    end
  end

  def sheet_template_card_filter_data(sheet_template)
    { table_filter_target: "card", origin: template_choice_origin(sheet_template) }
  end

  def choice_tile_classes
    CHOICE_TILE_CLASSES
  end

  def template_tile_classes
    TEMPLATE_TILE_CLASSES
  end

  def choice_check_classes
    CHOICE_CHECK_CLASSES
  end

  def create_template_card_classes
    CREATE_TEMPLATE_CARD_CLASSES
  end

  # A group of tiles has no Simple Form wrapper: its legend and its error reuse the classes of the fields
  def choice_legend_classes
    SimpleFormFieldClasses::LABEL
  end

  def choice_error_classes
    SimpleFormFieldClasses::ERROR
  end

  # Another template removes what was prepared for this one (SheetTemplateChoice): asked first
  def template_change_confirm_data(game_table)
    return {} unless game_table.sheet_template_id_in_database && game_table.prepared_content?

    { controller: "template-change-confirm",
      action: "change->template-change-confirm#ask keydown->template-change-confirm#followKeys " \
              "focusout->template-change-confirm#leaveTheRow " \
              "template-language:changed@window->template-change-confirm#forgetUnchecked",
      template_change_confirm_question_value: t("game_tables.details_form.template_change_question"),
      confirm_button: t("game_tables.details_form.template_change_confirm"), confirm_variant: "danger" }
  end

  # The template is required: once refused, its radio buttons are marked invalid and point to the message
  def sheet_template_choice_aria(game_table)
    return {} unless game_table.errors.include?(:sheet_template)

    { invalid: true, describedby: "sheet-template-error" }
  end

  def cover_choice_label(cover_image)
    t("game_tables.covers.#{cover_image}")
  end

  # A row of choices filtered by pills (the filter controller of "My tables") or by a selector of language (the row of
  # the templates, template_language_controller.js): the arrows are recounted after each filter, and the pills say
  # again whether a card is left once the language changes
  def choice_row_data(filterable:, language_choice: false)
    filters = [("table-filter" if filterable), ("template-language" if language_choice)].compact
    return { controller: "card-row" } if filters.empty?

    actions = filters.map { |filter| "#{filter}:changed->card-row#toggleButtons" }
    actions << "template-language:changed->table-filter#showMatchingCards" if filters.size == 2
    { controller: ["card-row", *filters].join(" "), action: actions.join(" ") }
  end

  # One pill per theme of the covers (GameTable::COVER_THEMES), in the "theme" group
  def cover_filters
    GameTable::COVER_THEME_NAMES.map do |theme|
      { group: "theme", value: theme, label: t("game_tables.cover_themes.#{theme}") }
    end
  end

  # Read by table_filter_controller.js to show or hide the cover
  def cover_card_filter_data(cover_image)
    { table_filter_target: "card", theme: GameTable::COVER_THEMES.fetch(cover_image) }
  end

  private

  def template_choice_origin(sheet_template)
    sheet_template.owner_id ? "mine" : "base"
  end
end
