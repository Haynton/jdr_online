# The game master gives an item to a player or to a creature from the game room (the panel « Objets »): a copy of an
# item the table offers (Catalogs::TableCatalog) goes into the inventory of the character of one of its players, or of
# one of its NPCs, enemies or companions not defeated (decision of Anthony, 5 December: each creature has its own
# sheet), with how many. Checked by the server: the game master of the table (TableOfGameMaster), an item of its
# catalog, a character of the table; anything else is a 404. A weapon, an armour, a shield or ammunition may get a
# magic (Catalogs::Enchantments: +1, Flame Tongue...), only one that goes on it. The gift is written in the feed of the
# table (ChatMessage), for everyone, or for the game master alone when a creature gets it (the players never learn
# what an enemy carries); back to the room, the panel still open, it is also said in a bubble. The room of the player
# is refreshed by their own stream (decision of 29 November): their inventory, the weight they carry and their speed
# show the gift at once, in their language
module GameTables
  class ItemGiftsController < ApplicationController
    include TableOfGameMaster

    QUANTITIES = InventoryItem::QUANTITIES

    def create
      item = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: params.require(:key))
      character = receiver
      quantity = params[:quantity].to_i.clamp(QUANTITIES.min, QUANTITIES.max)
      given = InventoryItem.from_entry(item, quantity: quantity, enchantment: enchantment_for(item))
      character.inventory_items << given
      ChatMessage.record_event(@game_table, :item_given, game_master_only: !character.pc?,
                                                         item: given.name, character: character.name, count: quantity)
      Turbo::StreamsChannel.broadcast_refresh_to(@game_table, character.participation) if character.pc?
      redirect_to game_table_path(@game_table),
                  notice: t(".given", count: quantity, item: given.name, character: character.name)
    end

    private

    # A character of one of its players, or a creature still standing
    def receiver
      character = @game_table.characters.find(params.require(:character_id))
      raise ActiveRecord::RecordNotFound if character.draft? || character.defeated?

      character
    end

    # The magic put on it (« Magie »), only one that goes on that item; none for a plain item
    def enchantment_for(item)
      key = params[:enchantment].presence
      return unless key

      Catalogs::Enchantments.new(@game_table).for(item).find { |enchantment| enchantment.key == key } ||
        raise(ActiveRecord::RecordNotFound)
    end
  end
end
