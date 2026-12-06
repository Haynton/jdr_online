# An item of a player's character goes to the character of another player of the table (decision of Anthony,
# 6 December: a player gives an item of their inventory, GameTables::OwnItemGiftsController; the game master moves
# one from a player to another, GameTables::ItemTransfersController), as many as chosen: the whole line moves, or
# the line keeps the rest and the receiver gets a copy of it with what was given. Either way, it arrives taken off
# and not attuned (the receiver equips it, attunes it, as the rules say). Who may give it, and whether a curse holds
# it, is checked by the controller. Returns the item the receiver now carries
class ItemTransfer
  # Its own values, never copied to the copy: its line, its owner, how many, worn, attuned
  NOT_COPIED = %w[id character_id quantity equipped attuned created_at updated_at].freeze

  def initialize(item, receiver:, quantity:)
    @item = item
    @receiver = receiver
    @quantity = quantity.to_i.clamp(1, item.quantity)
  end

  attr_reader :quantity

  def call
    InventoryItem.transaction do
      @item.lock!
      @quantity = @quantity.clamp(1, @item.quantity)
      @quantity == @item.quantity ? move_the_whole_line : split_the_line
    end
  end

  private

  def move_the_whole_line
    @item.update!(character: @receiver, equipped: false, attuned: false)
    @item
  end

  def split_the_line
    @item.update!(quantity: @item.quantity - @quantity)
    @receiver.inventory_items.create!(@item.attributes.except(*NOT_COPIED).merge("quantity" => @quantity))
  end
end
