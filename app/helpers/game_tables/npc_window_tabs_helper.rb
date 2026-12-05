# The tabs of the window of a saved NPC or enemy (game_tables/npcs/_window_tabs): « En jeu », « Inventaire » and
# « Fiche » from the game room, « Fiche » and « Inventaire » in « Préparer ma campagne » (decisions of Anthony,
# 5 December), drawn as the tabs of a binder
module GameTables
  module NpcWindowTabsHelper
    # The tabs of the window opened from the game room (game_tables/npcs/_window_tabs), in their order
    WINDOW_TABS = %w[in_play inventory sheet].freeze
    # Out of the game room, the sheet first (decision of Anthony, 5 December: « la fiche en premier »)
    PREPARATION_TABS = %w[sheet inventory].freeze
    # What each tab shows: its partial (written in full), its margins, whether its changes keep the window open
    WINDOW_PANELS = {
      "in_play" => { partial: "game_tables/npcs/in_play", classes: "overflow-y-auto px-6 py-5",
                     keeps_dialog_open: true },
      "inventory" => { partial: "game_tables/npc_inventory_items/list", classes: "overflow-y-auto px-6 py-4",
                       keeps_dialog_open: true },
      "sheet" => { partial: "game_tables/npcs/form", classes: "flex flex-col", keeps_dialog_open: false }
    }.freeze
    # Drawn as the tabs of a binder (decision of Anthony, 5 December: « un vrai système d'onglets, comme des pages »):
    # on the band of the page under the title, the chosen one on the surface of the window, joined to it (its border
    # line, none under it); the others muted, as if behind. The focus: a ring inside the tab, following its rounded top
    WINDOW_TAB_LIST_CLASSES = "flex shrink-0 items-end gap-1 border-b border-line bg-page px-4".freeze
    WINDOW_TAB_CLASSES = %w[
      -mb-px h-10 cursor-pointer rounded-t-lg border border-transparent px-4 text-sm font-medium text-muted
      transition-colors hover:text-ink aria-selected:border-line aria-selected:border-b-surface aria-selected:bg-surface
      aria-selected:font-semibold aria-selected:text-ink focus-visible:outline-none focus-visible:ring-2
      focus-visible:ring-focus-ring focus-visible:ring-inset
    ].join(" ").freeze

    # A tab hidden by the CSS from the first paint when another is shown first (tabs_controller.js then hides it by
    # its attribute): nothing flashes as the window opens
    def npc_window_panel_classes(selected_index, index)
      selected_index == index ? "min-h-0 flex-1" : "min-h-0 flex-1 scripted:hidden"
    end

    # Its tabs: « En jeu » only from the game room (group: its place there); out of it, in « Préparer ma campagne »,
    # « Fiche » then « Inventaire » (decision of Anthony, 5 December)
    def npc_window_tabs(group)
      group ? WINDOW_TABS : PREPARATION_TABS
    end

    # The tab shown first: the one asked (« Inventaire » of the card of its turn), the sheet when its form was refused
    def npc_window_selected_tab(npc, asked_tab, parts)
      return parts.index("sheet") if npc.errors.any?

      parts.index(asked_tab) || 0
    end
  end
end
