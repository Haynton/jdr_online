# The page « Préparer ma campagne » (game_tables/preparations/show) and the summary of « Mes tables »: its tiles, what
# each one says the table holds (TablePreparation), the paths of its tabs
module TablePreparationHelper
  # The tabs of the page, in the order of the work (decision of 29 November): the creatures first, then the spells and
  # items, then the maps, where the creatures prepared are placed. Their icons written in full
  TAB_ICONS = {
    "npcs" => "shared/icons/swords", "catalog" => "shared/icons/wand_sparkles", "maps" => "shared/icons/map"
  }.freeze
  # The content of each tab, the one of its step of the creation, then the windows it opens: written in full
  PANEL_PARTIALS = {
    "npcs" => "game_tables/casts/panel",
    "catalog" => "game_tables/catalogs/panel",
    "maps" => "game_tables/map_lists/panel"
  }.freeze
  DIALOG_PARTIALS = {
    "npcs" => %w[game_tables/npcs/dialog game_tables/bestiaries/dialog],
    "catalog" => %w[game_tables/catalogs/dialog game_tables/catalog_pickers/dialog],
    "maps" => %w[game_tables/game_maps/dialog]
  }.freeze
  TILE_CLASSES = "flex flex-col gap-2 rounded-xl bg-surface p-4 text-left transition-shadow focus-visible:outline-2 " \
                 "focus-visible:outline-offset-2 focus-visible:outline-focus-ring".freeze
  TILE_STATE_CLASSES = {
    current: "ring-2 ring-brass",
    other: "ring-1 ring-line hover:ring-field-line"
  }.freeze
  # Gold tonal when the table holds none of it and the game needs it (no map: the board stays empty), neutral else
  STATE_PILL_CLASSES = {
    wanted: "bg-primary-soft text-primary-soft-ink ring-1 ring-inset ring-primary-soft-ink/50",
    plain: "bg-field text-ink"
  }.freeze

  def preparation_tab_path(game_table, tab)
    game_table_preparation_path(game_table, tab: tab)
  end

  # A tab of the spells and items: on the page « Préparer ma campagne », or on the step of the creation
  def catalog_kind_path(game_table, kind, preparation: false)
    return game_table_preparation_path(game_table, tab: "catalog", kind: kind) if preparation

    edit_game_table_catalog_path(game_table, kind: kind)
  end

  def preparation_panel_partial(tab)
    PANEL_PARTIALS.fetch(tab)
  end

  def preparation_dialog_partials(tab)
    DIALOG_PARTIALS.fetch(tab)
  end

  # Where the maps of a table are listed: the step « Cartes » while it is a draft (until the creation in three steps),
  # the page « Préparer ma campagne » once it is ready. The back link of the map editor, the end of a deletion
  def table_maps_path(game_table)
    return edit_game_table_map_list_path(game_table) if game_table.draft?

    game_table_preparation_path(game_table, tab: "maps")
  end

  def preparation_tile_classes(current)
    "#{TILE_CLASSES} #{TILE_STATE_CLASSES.fetch(current ? :current : :other)}"
  end

  def preparation_tab_icon(tab)
    render TAB_ICONS.fetch(tab), css_class: "size-5"
  end

  # What a tile says the table holds: « Tel quel » while nothing is added to the template, « Aucune » for the maps
  def preparation_state(tab, preparation)
    case tab
    when "npcs" then creature_state(preparation.creature_count)
    when "catalog" then catalog_state(preparation.catalog_changes)
    else map_state(preparation.map_count)
    end
  end

  def preparation_state_classes(tab, preparation)
    wanted = tab == "maps" && preparation.map_count.zero?
    pill_classes = STATE_PILL_CLASSES.fetch(wanted ? :wanted : :plain)
    "rounded-full px-2 py-0.5 text-xs font-medium whitespace-nowrap #{pill_classes}"
  end

  def table_preparation(game_table)
    TablePreparation.new(game_table)
  end

  # A line of the summary of « Mes tables »: in gold when the table holds none of it and the game needs it
  def preparation_summary_link_classes(tab, preparation)
    wanted = tab == "maps" && preparation.map_count.zero?
    "font-semibold hover:underline #{wanted ? 'text-primary-soft-ink' : 'text-ink'}"
  end

  # The section of the window of the settings the tile « Règles » opens: the rules of the characters when the template
  # has some, else the section General
  def preparation_rules_section(table_settings_sections)
    table_settings_sections.include?("characters") ? "characters" : "general"
  end

  private

  def creature_state(count)
    return t("game_tables.preparations.states.as_is") if count.zero?

    t("game_tables.preparations.states.creatures", count: count)
  end

  def catalog_state(changes)
    return t("game_tables.preparations.states.as_is") if changes.none?

    %i[modified added removed].filter_map do |change|
      count = changes.public_send(change)
      t("game_tables.preparations.states.#{change}", count: count) if count.positive?
    end.join(" · ")
  end

  def map_state(count)
    count.zero? ? t("game_tables.preparations.states.no_map") : t("game_tables.preparations.states.maps", count: count)
  end
end
