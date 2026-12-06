# An item of a player's character handed to another character of the table (ItemTransfer; decision of Anthony,
# 6 December): by its player to the character of another player (GameTables::OwnItemGiftsController), or by the game
# master to another player's or to a creature still standing (GameTables::ItemTransfersController; the controller says
# who may receive it: item_receivers). Anyone else, a draft or a creature defeated, is a 404. Written in the feed of the
# table: for everyone when a player receives it (what a player carries is no secret), for the game master alone when a
# creature does (the players never learn what an enemy carries). What the item changes on a player's character goes to
# the whole table, and the room of its player is refreshed: their inventory shows it at once
module HandsItemsOver
  extend ActiveSupport::Concern

  private

  def hand_over(item, event_key)
    giver = item.character
    receiver = receiver_of(item)
    name = item.name
    transfer = ItemTransfer.new(item, receiver: receiver, quantity: params[:quantity])
    transfer.call
    ChatMessage.record_event(giver.game_table, event_key, game_master_only: !receiver.pc?, item: name,
                                                          giver: giver.name, receiver: receiver.name,
                                                          count: transfer.quantity)
    show_to_the_receiver(receiver)
  end

  def receiver_of(item)
    receiver = item_receivers.find(params.require(:character_id))
    raise ActiveRecord::RecordNotFound if receiver.draft? || receiver.defeated? || receiver == item.character

    receiver
  end

  def show_to_the_receiver(receiver)
    return unless receiver.pc?

    share_the_new_values(receiver.reload)
    Turbo::StreamsChannel.broadcast_refresh_to(receiver.game_table, receiver.participation)
  end
end
