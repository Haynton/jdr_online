# The board of the home page (home_board_controller.js): the map « L'étage » of MapPresets, two heroes in the hall,
# the goblins by the stairs, hidden from the players, and blocked zones on the column and the statues
module HomePageHelper
  HOME_BOARD_MAP = "upper_floor".freeze
  HOME_BOARD_TOKENS = [
    { id: "witch", kind: "pc", picture: "home/tokens/witch.webp", column: 17, row: 8 },
    { id: "druid", kind: "pc", picture: "home/tokens/druid.webp", column: 18, row: 9 },
    { id: "goblin_chief", kind: "monster", picture: "home/tokens/goblin-chief.webp", column: 4, row: 6 },
    { id: "goblin_shouting", kind: "monster", picture: "home/tokens/goblin-shouting.webp", column: 6, row: 8 },
    { id: "goblin_right", kind: "monster", picture: "home/tokens/goblin-right.webp", column: 6, row: 11 },
    { id: "goblin_sly", kind: "monster", picture: "home/tokens/goblin-sly.webp", column: 8, row: 14 }
  ].freeze
  HOME_BOARD_BLOCKED_CELLS = %w[11,6 15,14 22,6 7,13].freeze
  # When the board comes into view, the witch walks around the round table, stopped by a trap only the game master sees
  HOME_BOARD_OPENING_WALK = [[17, 8], [16, 9], [15, 10], [14, 10], [13, 10], [12, 10]].freeze
  HOME_BOARD_TRAP = { "column" => 12, "row" => 10, "hidden" => true, "damage" => 6 }.freeze
  HOME_BOARD_GAME_MASTER_LAYOUT = { "blocked" => HOME_BOARD_BLOCKED_CELLS, "events" => [HOME_BOARD_TRAP] }.freeze
  # A turn of a hero of « Fantasy héroïque »: 9 m in cells of 1,5 m, 30 ft in cells of 5 ft
  HOME_BOARD_SPEED = 6
  # When the template is not in the base (an empty one)
  HOME_BOARD_DEFAULT_GRID = { "cell_length" => 1.5, "unit" => "m" }.freeze
  CHAT_MESSAGES = %i[game_master moved goblins trap revealed hidden_again].freeze
  # The illustration of a provided template, by its icon: a cover of the tables, or a map ready to play for the board
  # without rules
  TEMPLATE_ILLUSTRATIONS = { "swords" => "covers/dragon.webp", "skull" => "covers/lovecraft.webp" }.freeze
  TEMPLATE_ILLUSTRATION_MAPS = { "scroll_text" => "camp" }.freeze
  # A few spell cards of « Fantasy héroïque », fanned on each side of the die (pages/_spell_fan), cut by the edge of
  # the page, laid a little unevenly, as if dropped on the table; the outer card of each fan drawn last, on top
  FANNED_SPELLS_TEMPLATE_ICON = "swords".freeze
  # The map the editor of the home page opens on (pages/_map_editor_demo): barely drawn, to go on drawing
  HOME_EDITOR_MAP = "sketch".freeze
  # Big enough for a finger: on a phone, the map opens zoomed in to cells of this size
  HOME_EDITOR_OPENING_CELL_PIXELS = 24
  # From a computer, the map opens on the rows of its drawing, around its middle
  HOME_EDITOR_OPENING_ROWS = 20
  # The bar of tools and the panel of the editor of the home page, centered, at the height of the bar's tools
  HOME_EDITOR_ISLAND_HEIGHT = "md:h-[32.375rem]".freeze
  # On a phone, the panel lies under the map instead of over it, and the bar of tools at the foot of the map; from
  # 768 px, both float over the map as in « Mes cartes » (MapEditorLayoutHelper)
  HOME_EDITOR_PANEL_CLASSES = [
    MapEditorLayoutHelper::ISLAND_CLASSES, "relative z-20 mx-3 mt-3 flex max-h-96 flex-col overflow-hidden",
    "md:absolute md:top-1/2 md:right-3 md:mx-0 md:mt-0 md:max-h-none md:w-80 md:-translate-y-1/2",
    HOME_EDITOR_ISLAND_HEIGHT
  ].join(" ").freeze
  HOME_EDITOR_TOOLBAR_CLASSES = [
    MapEditorLayoutHelper::TOOLBAR_SHAPE_CLASSES, "bottom-3 md:max-h-[calc(100%-7rem)]",
    HOME_EDITOR_ISLAND_HEIGHT
  ].join(" ").freeze
  SPELL_FANS = {
    left: { keys: %w[shield magic-missile], frame: "w-60", position: "-left-20",
            places: ["top-3 right-0 rotate-[13deg]", "top-12 right-[5.75rem] rotate-[-5deg]"] },
    right: { keys: %w[cure-wounds invisibility fireball], frame: "w-80", position: "-right-24",
             places: ["top-10 left-0 rotate-[-15deg]", "top-0 left-[5.25rem] rotate-[-2deg]",
                      "top-9 left-[11.5rem] rotate-[11deg]"] }
  }.freeze
  FANNED_SPELL_KEYS = SPELL_FANS.values.flat_map { |fan| fan[:keys] }.freeze

  def home_board_data(sheet_template)
    map = home_board_map
    grid = sheet_template&.character_fields.to_h["grid"] || HOME_BOARD_DEFAULT_GRID
    { controller: "home-board", home_board_tokens_value: home_board_tokens.to_json,
      home_board_layout_value: map.layout.to_json, home_board_blocked_cells_value: HOME_BOARD_BLOCKED_CELLS.to_json,
      home_board_trap_value: HOME_BOARD_TRAP.to_json, home_board_opening_walk_value: HOME_BOARD_OPENING_WALK.to_json,
      home_board_columns_value: map.columns, home_board_rows_value: map.rows,
      home_board_cell_length_value: grid["cell_length"], home_board_messages_value: home_board_messages(grid).to_json }
  end

  # The game master sees the blocked zones and the trap, the players do not
  def home_board_map_data(game_master_side: false)
    map = home_board_map
    layout = game_master_side ? map.layout.merge(HOME_BOARD_GAME_MASTER_LAYOUT) : map.layout
    { controller: "map-preview", map_preview_layout_value: layout.to_json, map_preview_columns_value: map.columns,
      map_preview_rows_value: map.rows, map_preview_ground_dots_value: false,
      home_board_target: game_master_side ? "gameMasterMap" : "playersMap",
      action: "pointerdown->home-board#press pointermove->home-board#drag pointerup->home-board#release " \
              "pointercancel->home-board#release wheel->home-board#zoomWithWheel " \
              "gesturestart->home-board#startGesture gesturechange->home-board#zoomWithGesture" }
  end

  def home_board_view_box = home_map_view_box(home_board_map)

  def home_map_view_box(map)
    "0 0 #{map.columns * MapEditorHelper::MAP_CELL_SIZE} #{map.rows * MapEditorHelper::MAP_CELL_SIZE}"
  end

  # The middle of the map, in the proportions of the picture of a card (16:9), two thirds of its width
  def template_map_view_box(map)
    width = map.columns * MapEditorHelper::MAP_CELL_SIZE * 2 / 3.0
    height = width * 9 / 16
    left = ((map.columns * MapEditorHelper::MAP_CELL_SIZE) - width) / 2
    top = ((map.rows * MapEditorHelper::MAP_CELL_SIZE) - height) / 2
    [left, top, width, height].map { |number| number.round(1) }.join(" ")
  end

  def template_illustration(sheet_template)
    TEMPLATE_ILLUSTRATIONS.fetch(sheet_template.icon, "covers/#{GameTable::DEFAULT_COVER_IMAGE}.webp")
  end

  def template_illustration_map(sheet_template)
    preset = TEMPLATE_ILLUSTRATION_MAPS[sheet_template.icon]
    preset && MapPresets.find(preset)
  end

  # What the map editor needs (MapEditorHelper#map_editor_data), without a map to save to
  def home_map_editor_data
    map = home_editor_map
    { controller: "map-editor", map_editor_layout_value: map.layout.to_json, map_editor_columns_value: map.columns,
      map_editor_rows_value: map.rows, map_editor_figure_labels_value: map_editor_figure_labels.to_json,
      map_editor_token_characters_value: {}.to_json, map_editor_event_labels_value: {}.to_json,
      map_editor_page_scrolls_value: true, map_editor_opening_cell_pixels_value: HOME_EDITOR_OPENING_CELL_PIXELS,
      map_editor_opening_rows_value: HOME_EDITOR_OPENING_ROWS, **map_editor_texts }
  end

  def home_editor_map = (@home_editor_map ||= MapPresets.find(HOME_EDITOR_MAP))

  private

  def home_board_map = (@home_board_map ||= MapPresets.find(HOME_BOARD_MAP))

  def home_board_tokens
    HOME_BOARD_TOKENS.map do |token|
      token.merge(name: t("pages.home.board.tokens.#{token[:id]}"), picture: image_path(token[:picture]),
                  hidden: token[:kind] == "monster", speed: HOME_BOARD_SPEED)
    end
  end

  # The distance is written by the board as the token moves: its place is kept for it
  def home_board_messages(grid)
    distance = t("pages.home.board.distance", distance: "__distance__", unit: grid["unit"])
    damage = t("pages.home.board.damage", amount: HOME_BOARD_TRAP["damage"])
    CHAT_MESSAGES.index_with { |key| t("pages.home.board.chat.#{key}") }.merge(distance:, damage:)
  end
end
