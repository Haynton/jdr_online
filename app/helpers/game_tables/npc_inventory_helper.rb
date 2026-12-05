# What an NPC or an enemy carries, in its window (game_tables/npc_inventory_items/_list): its items by name, and the
# weapons « En main »
module GameTables
  module NpcInventoryHelper
    # What a creature carries, by name (game_tables/npc_inventory_items/_list)
    def npc_carried_items(npc)
      npc.inventory_items.sort_by { |item| I18n.transliterate(item.name).downcase }
    end

    # A weapon it carries that one of its attacks is named after (decision of Anthony, 5 December: its sheet says how it
    # fights, as a stat block; « En main » only shows the link, nothing is worked out from it)
    def npc_item_in_hand?(npc, item)
      @npc_attack_names ||= {}
      names = @npc_attack_names[npc.id] ||= Catalogs::CreatureWeapons.new(npc.game_table).attack_names(npc)
      item.weapon? && names.include?(item.name.downcase)
    end
  end
end
