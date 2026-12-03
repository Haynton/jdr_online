# A player changes the inventory of their character, from the panel « Inventaire » of the game room: equips an
# armour, a shield or a weapon, or takes it off (update; decision of 26 November: a switch « Équipé », the armour and
# the shield one at a time, Equippable), or takes one of an item out (destroy; decision of 26 November: one at a time,
# an arrow shot or a potion drunk; the last one, asked first, removes the line). Saved: only a player accepted at the
# table, and only an item of their own character; anyone else gets a 404. The answer redraws the panel in place, which
# stays open, and the armour class and the attacks it changes go to the whole table. A magic item that requires it is
# attuned the same way (a switch « Lié », Attunable). A cursed item attuned or worn holds its bearer (Cursable): its
# attunement isn't ended, it isn't taken off nor taken out, and the panel says so
module GameTables
  class InventoryItemsController < ApplicationController
    before_action :set_participation_and_item
    before_action :hold_by_the_curse, if: :giving_up_the_item?

    # Equips or takes off (equipped), or attunes or ends the attunement (attuned: a magic item that requires it, as
    # many at a time as the template says; past that, the panel says so)
    def update
      return attune if params.key?(:attuned)
      raise ActiveRecord::RecordNotFound unless @inventory_item.equippable?

      @inventory_item.equip(params[:equipped] == "1")
      redraw_inventory
    end

    def destroy
      @inventory_item.take_one_away
      redraw_inventory
    end

    def attune
      raise ActiveRecord::RecordNotFound unless @inventory_item.requires_attunement?

      limit = @participation.game_table.attunement_limit
      error = @inventory_item.attune(params[:attuned] == "1", limit: limit)
      redraw_inventory(attunement_error: error && t(".too_many_attuned", count: limit))
    end

    private

    def set_participation_and_item
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      @inventory_item = @participation.character&.inventory_items&.find_by(id: params[:id])
      raise ActiveRecord::RecordNotFound unless @inventory_item
    end

    # The panel in place, and what the equipment changes (the armour class, the attacks) for the whole table, as the
    # hit points are (game_tables/character_vitals/_streams)
    # Ending its attunement, taking it off or taking one out
    def giving_up_the_item?
      action_name == "destroy" || params[:attuned] == "0" || params[:equipped] == "0"
    end

    def hold_by_the_curse
      return unless @inventory_item.bound_by_curse?

      redraw_inventory(item_error: t("game_tables.inventory_items.held_by_curse", name: @inventory_item.name))
    end

    # What the inventory changes of the character goes to the whole table (its armour class, its attacks, its speed),
    # and what is left of its moves to its player and the game master, on its turn: the streams sent, for the answer
    def share_the_new_values(character)
      shared = render_to_string(partial: "game_tables/character_vitals/streams", formats: [:turbo_stream],
                                locals: { character: character })
      Turbo::StreamsChannel.broadcast_stream_to(@participation.game_table, content: shared)
      TurnByTurns::MovementSender.new(@participation.game_table).after_inventory_change(character)
      shared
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
end
