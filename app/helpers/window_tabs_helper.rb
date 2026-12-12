# The tabs of a window drawn as the tabs of a binder (decision of Anthony, 5 December: « un vrai système d'onglets,
# comme des pages »), shared by the window of a creature (game_tables/npcs/_window_tabs) and « Ma fiche » of a player
# (game_rooms/_sheet_window): on the band of the page under the title, the chosen one on the surface of the window,
# joined to it (its border line, none under it); the others muted, as if behind. The focus: a ring inside the tab,
# following its rounded top
module WindowTabsHelper
  # The title band above the tabs, roomy (decision of Anthony, 6 December: « plus d'espace au-dessus des onglets »),
  # clear of the stepped corners of the frame (shared/_window_frame)
  WINDOW_HEADER_CLASSES = "flex shrink-0 items-start justify-between gap-4 pt-6 pr-14 pb-6 pl-8".freeze
  # Its cross in the place of the stepped corner at the top right, 6 px from the line of the frame (6 px in), as in
  # every window framed in gold (WindowControlsHelper::FRAMED_CLOSE_CLASSES)
  WINDOW_CLOSE_CLASSES = "absolute top-3 right-3 z-30 [--close-radius:4px]".freeze
  # Without its display: a list shown from the first paint is « hidden scripted:flex », else « flex » under the
  # hidden attribute. Its line at the bottom is a shadow inside it, which the chosen tab covers: a border would need
  # the tab to step over it (-mb-px), and the list, which scrolls sideways on a phone, would cut that pixel off
  WINDOW_TAB_LIST_CLASSES = %w[
    shrink-0 items-end gap-1 overflow-x-auto bg-page px-8 shadow-[inset_0_-1px_0_var(--color-line)] no-scrollbar
  ].join(" ").freeze
  # The same tabs in a panel (« Ma fiche »), lined up on the title of its head, 16 px from the edge
  PANEL_TAB_LIST_CLASSES = WINDOW_TAB_LIST_CLASSES.sub("px-8", "px-4").freeze
  WINDOW_TAB_CLASSES = %w[
    h-8 shrink-0 cursor-pointer rounded-t-lg border border-transparent px-3 text-[13px] font-medium
    whitespace-nowrap text-muted transition-colors hover:text-ink aria-selected:border-line
    aria-selected:border-b-surface aria-selected:bg-surface aria-selected:font-semibold aria-selected:text-ink
    focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-focus-ring focus-visible:ring-inset
  ].join(" ").freeze

  # A tab stops scrolling above the line and the corners of the frame (shared/_window_frame): its text ran under them
  WINDOW_PANEL_CLASSES = "mb-6 min-h-0 flex-1".freeze

  # A tab hidden by the CSS from the first paint when another is shown first (tabs_controller.js then hides it by
  # its attribute): nothing flashes as the window opens
  def window_panel_classes(selected_index, index)
    selected_index == index ? WINDOW_PANEL_CLASSES : "#{WINDOW_PANEL_CLASSES} scripted:hidden"
  end
end
