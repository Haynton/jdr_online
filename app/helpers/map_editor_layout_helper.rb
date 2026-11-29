# The frame of the map editor (map_templates/_editor, decision of 29 November): the map on the whole screen and,
# floating over it like the islands of the game room, the name and the way of making the map at the top, a bar of
# tools on the left whose names show on hover (the bar of the game room), and a panel on the right that folds, with
# its tabs and its sections that fold, like the panels of Figma. Its classes, written once
module MapEditorLayoutHelper
  # An island over the map: the islands of the game room
  ISLAND_CLASSES = GameRoomHelper::ISLAND_CLASSES
  # The bar of tools on the left, centred on the height of the screen: 60 px wide folded, unfolded on hover or with
  # the keyboard to show the names (GameRoomToolbarHelper::TOOLBAR_WIDTH_CLASSES). On a phone, a row at the bottom of
  # the screen, just over the panel (over its head once it is folded), which scrolls sideways when its tools do not
  # hold in it
  TOOLBAR_CLASSES = [
    ISLAND_CLASSES, "group/bar absolute z-30 flex gap-0.5 p-1.5 no-scrollbar",
    "right-3 bottom-[calc(45dvh+1.5rem)] left-3 overflow-x-auto max-md:group-has-[[data-collapsed]]/editor:bottom-20",
    "md:top-1/2 md:right-auto md:bottom-auto md:w-15 md:max-h-[calc(100dvh-17rem)] md:-translate-y-1/2 md:flex-col",
    GameRoomToolbarHelper::TOOLBAR_WIDTH_CLASSES
  ].join(" ").freeze
  # A line between two groups of tools: across the bar, upright in the row of a phone
  TOOLBAR_SEPARATOR_CLASSES = "mx-0.5 my-1.5 w-px shrink-0 bg-line md:mx-1.5 md:my-1 md:h-px md:w-auto".freeze
  # A tool of the bar: its icon, its name beside it once the bar unfolds; pressed while it is the tool in use
  TOOLBAR_TOOL_CLASSES = [
    GameRoomToolbarHelper::TOOLBAR_TOOL_CLASSES.sub("text-muted", "text-ink"),
    "aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink disabled:cursor-not-allowed disabled:opacity-50",
    "disabled:hover:bg-transparent"
  ].join(" ").freeze
  TOOLBAR_LABEL_CLASSES = GameRoomToolbarHelper::TOOLBAR_LABEL_CLASSES
  # The panel on the right, from the top to the bottom of the screen, 320 px from 768 px; folded, only its head stays
  # (data-collapsed, collapsible_panel_controller.js). On a phone, the lower part of the screen
  PANEL_CLASSES = [
    ISLAND_CLASSES, "group/panel absolute right-3 bottom-3 left-3 z-20 flex max-h-[45dvh] flex-col overflow-hidden",
    "md:top-3 md:left-auto md:max-h-none md:w-80 data-collapsed:max-h-none data-collapsed:md:bottom-auto"
  ].join(" ").freeze
  # A tab of the panel (decision of 29 November: plain words did not read as tabs): its icon and its name, half the
  # width of the head each, 56 px high (the folded panel 58 with its border, Anthony's request), a line of brass under
  # the open one, like the tabs of the creation of a character; no line while the panel is folded (nothing is open)
  PANEL_TAB_CLASSES = %w[
    -mb-px flex h-14 min-w-0 flex-1 items-center justify-center gap-2 border-b-2 border-transparent px-2 text-[13px]
    font-medium text-muted transition-colors hover:bg-surface-raised hover:text-ink aria-selected:border-brass
    aria-selected:font-semibold aria-selected:text-ink focus-visible:outline-2 focus-visible:-outline-offset-2
    focus-visible:outline-focus-ring group-data-collapsed/panel:aria-selected:border-transparent
  ].join(" ").freeze
  # The icons of the tabs, written in full: a search for a partial finds them
  PANEL_TAB_ICON_PARTIALS = {
    "build" => "shared/icons/pickaxe", "scene" => "shared/icons/users_round"
  }.freeze
  # The size of the brush in the bar of tools, written in the place of an icon (« 2×2 »), in a frame of its size
  BRUSH_SIZE_MARK_CLASSES = %w[
    flex size-5 shrink-0 items-center justify-center rounded-[4px] border border-current text-[9px] font-bold
    tabular-nums
  ].join(" ").freeze
end
