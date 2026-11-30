# The pages of « Mes cartes » (MapTemplatesController) and the map editor
module MapTemplatesHelper
  # A tool of the panel of the editor, a tile like those of the prototype: once pressed, the gold of a chosen card
  # (only primary-soft-ink on primary-soft: 6.05 and 8.24)
  MAP_TOOL_CLASSES = %w[
    block w-full rounded-[10px] border border-line bg-surface px-0.5 pt-1.5 pb-1 text-center text-[10.5px] leading-tight
    text-ink transition-colors hover:bg-surface-raised aria-pressed:border-brass aria-pressed:bg-primary-soft
    aria-pressed:font-semibold aria-pressed:text-primary-soft-ink aria-pressed:ring-1 aria-pressed:ring-brass
    aria-pressed:ring-inset focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # A choice of the switch « Dessiner | Image » of the bar (map_templates/_making_choices): half of the switch each, the
  # chosen one in the tonal gold of a chosen card (only primary-soft-ink on primary-soft: 6.05 and 8.24)
  MAKING_CHOICE_CLASSES = %w[
    flex h-7.5 flex-1 items-center justify-center gap-1.5 rounded-md px-2.5 text-[13px] whitespace-nowrap text-muted
    transition-colors hover:bg-surface-raised hover:text-ink has-checked:bg-primary-soft
    has-checked:text-primary-soft-ink has-checked:ring-1 has-checked:ring-brass has-checked:ring-inset
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The zone to drop the picture of a map on (the tab Image): dashed like the cards still to fill, gold while a file is
  # dragged over it
  PICTURE_DROP_ZONE_CLASSES = %w[
    grid justify-items-center gap-2 rounded-xl border-2 border-dashed border-field-line px-4 py-5 text-center
    transition-colors data-dragging:border-brass data-dragging:bg-primary-soft
  ].join(" ").freeze
  # A family of the tab Objects, a pill like the filters of « Mes tables »: tonal gold once chosen
  MAP_FAMILY_TAB_CLASSES = %w[
    h-7 flex-1 rounded-full border border-line bg-surface px-2 text-xs font-semibold text-muted transition-colors
    hover:text-ink aria-selected:border-primary-soft-ink/50 aria-selected:bg-primary-soft
    aria-selected:text-primary-soft-ink focus-visible:outline-2 focus-visible:outline-offset-2
    focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The size of the grid in the bar at the top (map_templates/_grid_size): a pill on the field background, like the
  # numbers of the creation of a character, « − » and « + » round inside it around the number of columns
  MAP_GRID_SIZE_CLASSES = %w[
    inline-flex h-9 items-center rounded-full bg-field px-1 [&_button]:size-7 [&_button]:rounded-full
  ].join(" ").freeze
  MAP_SIZE_BUTTON_CLASSES = %w[
    flex shrink-0 items-center justify-center text-ink transition-colors hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The number of columns, without the arrows of a number field (the buttons around it do that)
  MAP_COLUMNS_FIELD_CLASSES = [
    "h-8 w-10 rounded-full border-0 bg-transparent text-center text-sm font-semibold text-ink tabular-nums",
    "focus:bg-surface focus:outline-none", *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze
  # A button floating over the board (help, zoom), square with rounded corners (Anthony's request, rather than round):
  # the surface of the panels, a shadow to stand out of the map
  MAP_FLOATING_BUTTON_CLASSES = %w[
    flex size-10 items-center justify-center rounded-xl border border-line bg-surface text-ink shadow-md
    transition-colors hover:bg-surface-raised focus-visible:outline-2 focus-visible:outline-offset-2
    focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The icons of the zoom buttons, written in full: a search for a partial finds them
  ZOOM_ICON_PARTIALS = {
    "plus" => "shared/icons/plus", "minus" => "shared/icons/minus", "maximize" => "shared/icons/maximize"
  }.freeze
  # The name in the bar, typed like the name of a table on its cover (decision of 29 November: the dotted line was not
  # pretty): the title itself, a light background when pointed at, the field background while typed in, red refused
  MAP_NAME_FIELD_CLASSES = %w[
    h-9 min-w-0 rounded-lg bg-transparent px-2 text-lg font-extrabold text-ink transition-colors
    hover:bg-surface-raised focus:bg-field focus:outline-none aria-invalid:bg-error-bg aria-invalid:ring-1
    aria-invalid:ring-error-ink
  ].join(" ").freeze
  # A line of the tab « Mise en scène » (map_templates/_token_tools): the token, the name, the role, pressed like a
  # tool; 60 px high, every line the same (Anthony's request: a long rule under a trap made its line taller)
  MAP_TOKEN_TOOL_CLASSES = %w[
    flex h-15 w-full items-center gap-2.5 overflow-hidden rounded-[10px] border border-line bg-surface px-2 text-ink
    transition-colors hover:bg-surface-raised aria-pressed:border-brass aria-pressed:bg-primary-soft
    aria-pressed:text-primary-soft-ink aria-pressed:ring-1 aria-pressed:ring-brass aria-pressed:ring-inset
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The grid of a map, in words: « 45 × 26 cases »
  def map_template_size(map_template)
    t("map_templates.size", columns: map_template.columns, rows: map_template.rows)
  end

  # The words of the figures of the drawing, by count (« 1 case », « 12 cases »), for the plural rules of the page
  def map_editor_figure_labels
    %i[cells walls doors objects].index_with { |figure| t("map_templates.editor.figures.#{figure}") }
  end

  # The tools of the editor, in the order of their registry: [[key, name], ...]
  def map_floor_tools
    MapFloors.keys.map { |key| [key, t("map_templates.floors.#{key}")] }
  end

  # The sides of the square the brush paints at each cell (Anthony's requests: the floors, the blocked zones, the eraser
  # and Take object away; the walls stay one side at a time). Chosen in the bar of tools, each click the next size
  BRUSH_SIZES = [1, 2, 3, 5].freeze

  def map_brush_sizes
    BRUSH_SIZES
  end

  def map_edge_tools
    MapEdges.keys.map { |key| [key, t("map_templates.edges.#{key}")] }
  end

  # The objects of a family: [[key, name, size]], the size written only for an object of more than one cell (« 2×1 »)
  def map_object_tools(family)
    MapObjects.of_family(family).map do |map_object|
      size = "#{map_object.width}×#{map_object.height}" unless map_object.width * map_object.height == 1
      [map_object.key, t("map_templates.objects.#{map_object.key}"), size]
    end
  end
end
