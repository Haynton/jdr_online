# An item of a player's character handed to another character of the table (ItemTransfer; decision of Anthony,
# 6 December): by its player to the character of another player (GameTables::OwnItemGiftsController), or by the game
# master to another player's or to a creature still standing (GameTables::ItemTransfersController; the controller says
# who may receive it: item_receivers). Anyone else, a draft or a creature defeated, is a 404. Written in the feed of the
# table: for everyone when a player receives it (what a player carries is no secret), for the game master alone when a
# creature does (the players never learn what an enemy carries). The receiver sees it at once (ShowsAGift)
module HandsItemsOver
  extend ActiveSupport::Concern

  included do
    include ShowsAGift
  end

  private

  # False when the item was handed over meanwhile: the page drawn again shows where it is now
  def hand_over(item, event_key)
    giver = item.character
    receiver = receiver_of(item)
    name = item.name
    transfer = ItemTransfer.new(item, receiver: receiver, quantity: params[:quantity])
    transfer.call
    record_the_gift(event_key, giver:, receiver:, item: name, count: transfer.quantity)
    show_the_gift(receiver)
    true
  rescue ItemTransfer::HandedOverMeanwhile
    false
  end

  def record_the_gift(event_key, giver:, receiver:, item:, count:)
    ChatMessage.record_event(giver.game_table, event_key, game_master_only: !receiver.pc?, item:,
                                                          giver: giver.name, receiver: receiver.name, count:)
  end

  def receiver_of(item)
    receiver = item_receivers.find(params.require(:character_id))
    raise ActiveRecord::RecordNotFound if receiver.draft? || receiver.defeated? || receiver == item.character

    receiver
  end
end
