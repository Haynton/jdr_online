# The game master gives a copy of an item of the table to one or several characters at once, players or creatures
# still standing; the feed line of a creature is for the game master alone (the players never learn what it carries)
module GameTables
  class ItemGiftsController < ApplicationController
    include TableOfGameMaster
    include AnswersInTheRoom
    include ShowsAGift

    QUANTITIES = InventoryItem::QUANTITIES

    def create
      item = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: params.require(:key))
      characters = receivers
      return answer_in_the_room(alert: t(".no_receiver")) if characters.empty?

      quantity = params[:quantity].to_i.clamp(QUANTITIES.min, QUANTITIES.max)
      enchantment = enchantment_for(item)
      given = Character.transaction do
        characters.map { |character| give(item, enchantment, character, quantity) }.first
      end
      characters.each { |character| show_the_gift(character) }
      answer_in_the_room(notice: given_message(given, quantity, characters))
    end

    private

    # Characters of its players, or creatures still standing; a single other one is a 404
    def receivers
      characters = @game_table.characters.where(id: Array(params[:character_ids])).order(:id).to_a
      raise ActiveRecord::RecordNotFound if characters.size != Array(params[:character_ids]).uniq.size
      raise ActiveRecord::RecordNotFound if characters.any? { |character| character.draft? || character.defeated? }

      characters
    end

    def give(item, enchantment, character, quantity)
      given = InventoryItem.from_entry(item, quantity: quantity, enchantment: enchantment)
      character.inventory_items << given
      given.save!
      ChatMessage.record_event(@game_table, :item_given, game_master_only: !character.pc?,
                                                         item: given.name, character: character.name, count: quantity)
      given
    end

    def given_message(given, quantity, characters)
      names = characters.map(&:name).to_sentence
      return t(".given", count: quantity, item: given.name, character: names) if characters.one?

      t(".given_to_each", count: quantity, item: given.name, characters: names)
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
