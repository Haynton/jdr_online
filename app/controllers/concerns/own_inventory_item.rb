# A player acts on an item of their own character from the panel « Inventaire » of the game room
# (GameTables::InventoryItemsController, GameTables::OwnItemGiftsController). Checked by the server: a player accepted
# at the table, and an item of their own character; anyone else gets a 404. A cursed item attuned or worn holds its
# bearer (Cursable): what gives it up is refused, and the panel says so. The answer redraws the panel in place, which
# stays open, and what the item changed (armour class, attacks, weight) goes to the whole table
module OwnInventoryItem
  extend ActiveSupport::Concern

  included do
    include SharesCharacterChanges

    before_action :set_participation_and_item
    before_action :hold_by_the_curse, if: :giving_up_the_item?
  end

  private

  # The item is the resource itself (inventory_items/:id) or the one a nested resource is under (:inventory_item_id)
  def set_participation_and_item
    @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
    item_id = params[:inventory_item_id] || params[:id]
    @inventory_item = @participation.character&.inventory_items&.find_by(id: item_id)
    raise ActiveRecord::RecordNotFound unless @inventory_item
  end

  def hold_by_the_curse
    return unless @inventory_item.bound_by_curse?

    redraw_inventory(item_error: t("game_tables.inventory_items.held_by_curse", name: @inventory_item.name))
  end

  def redraw_inventory(attunement_error: nil, item_error: nil)
    game_room = GameRoom.new(@participation)
    shared = share_the_new_values(@participation.character.reload)
    inventory = turbo_stream.replace("game-room-inventory", partial: "game_rooms/panels/inventory",
                                                            locals: { game_room: game_room,
                                                                      attunement_error: attunement_error,
                                                                      item_error: item_error })
    render turbo_stream: [inventory, shared].join
  end
end
