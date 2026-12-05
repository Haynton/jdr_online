# The tabs of the window of a saved NPC or enemy (game_tables/npcs/_window_tabs): « En jeu », « Inventaire » and
# « Fiche » from the game room, « Fiche » and « Inventaire » in « Préparer ma campagne » (decisions of Anthony,
# 5 December), drawn as the tabs of a binder (WindowTabsHelper)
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
