# What an NPC or an enemy carries, in its window (game_tables/npc_inventory_items/_list): its items by name, and the
# weapons « En main »
module GameTables
  module NpcInventoryHelper
    # What a creature carries, by name (game_tables/npc_inventory_items/_list)
    def npc_carried_items(npc)
      npc.inventory_items.sort_by { |item| I18n.transliterate(item.name).downcase }
    end

    # Who an item it carries may be handed to (game_rooms/_item_handover_dialog), by group as from a player's sheet
    # (GameRoom#item_receiver_groups): the finished characters of the players, then the other creatures still standing;
    # an empty group left out
    def npc_item_receiver_groups(npc)
      characters = npc.game_table.characters.includes(avatar_attachment: :blob).sort_by(&:name)
      players = characters.select { |character| character.pc? && !character.draft? }
      creatures = characters.reject { |character| character.pc? || character.defeated? || character == npc }
      { players: players, creatures: creatures }.select { |_group, receivers| receivers.any? }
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
