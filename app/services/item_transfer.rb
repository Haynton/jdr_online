# An item of a player's character goes to the character of another player of the table (decision of Anthony,
# 6 December: a player gives an item of their inventory, GameTables::OwnItemGiftsController; the game master moves
# one from a player to another, GameTables::ItemTransfersController), as many as chosen: the whole line moves, or
# the line keeps the rest and the receiver gets a copy of it with what was given; added to the same item the receiver
# carries already, when nothing tells them apart (« Flèches » on one line, not two). Either way, it arrives taken off
# and not attuned (the receiver equips it, attunes it, as the rules say). Who may give it, and whether a curse holds
# it, is checked by the controller. Returns the item the receiver now carries
class ItemTransfer
  # Its own values, never copied to the copy: its line, its owner, how many, worn, attuned
  NOT_COPIED = %w[id character_id quantity equipped attuned created_at updated_at].freeze
  # What tells two lines of the same item apart: one cursed and not the other, one sentient...
  SAME_ITEM_VALUES = %w[key name description properties curse_revealed curse_lifted sentience].freeze

  # The item changed hands between the check of the controller and the lock (the same gift twice, the GM at once)
  class HandedOverMeanwhile < StandardError; end

  def initialize(item, receiver:, quantity:)
    @item = item
    @giver_id = item.character_id
    @receiver = receiver
    @quantity = quantity.to_i.clamp(1, item.quantity)
  end

  attr_reader :quantity

  def call
    InventoryItem.transaction do
      @item.lock!
      raise HandedOverMeanwhile unless @item.character_id == @giver_id

      @quantity = @quantity.clamp(1, @item.quantity)
      same_item = same_item_carried
      next add_to(same_item) if same_item

      @quantity == @item.quantity ? move_the_whole_line : split_the_line
    end
  end

  private

  def same_item_carried
    return if @item.key.blank?

    @receiver.inventory_items.where(@item.attributes.slice(*SAME_ITEM_VALUES)).lock.detect do |carried|
      carried.quantity + @quantity <= InventoryItem::QUANTITIES.max
    end
  end

  def add_to(same_item)
    same_item.update!(quantity: same_item.quantity + @quantity)
    @quantity == @item.quantity ? @item.destroy! : @item.update!(quantity: @item.quantity - @quantity)
    same_item
  end

  def move_the_whole_line
    @item.update!(character: @receiver, equipped: false, attuned: false)
    @item
  end

  def split_the_line
    @item.update!(quantity: @item.quantity - @quantity)
    @receiver.inventory_items.create!(@item.attributes.except(*NOT_COPIED).merge("quantity" => @quantity))
  end
end
