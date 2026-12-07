module TurnItems
  # What the two ways of the window « Objets » of the card of the turn share (decisions of Anthony, 4 December):
  # only on the turn of the token, an item of its own character, the action of the turn the template names (ItemUses)
  # spent once, a line in the feed. Under the lock of the turn by turn, then of the token, then of the item (the order
  # of TokenMovement): two clicks at once never spend one action twice nor drink one potion twice. Raises Refused when
  # it may not be done
  class Base
    class Refused < StandardError; end

    def initialize(token, item_id, random: Random.new)
      @token = token
      @random = random
      @item_id = item_id
      @game_table = token.character.game_table
      @item_uses = @game_table.item_uses
    end

    def call
      ActiveRecord::Base.transaction do
        item = lock_the_turn_and_the_item
        raise Refused unless allowed?(item)

        @turn_action = turn_action_of(item)
        spend(@turn_action)
        act_on(item)
      end
    end

    private

    def lock_the_turn_and_the_item
      turn_by_turn = TurnByTurn.lock.find_by(game_table_id: @game_table.id)
      @token.lock!
      raise Refused unless turn_by_turn&.running? && turn_by_turn.current_board_token_id == @token.id

      @token.character.inventory_items.lock.find_by(id: @item_id) or raise Refused
    end

    def spend(key)
      raise Refused if key.nil? || @token.turn_action_spent?(key)

      @token.update!(turn_actions_spent: @token.turn_actions_spent + [key])
    end

    # With what the game master needs to undo it from the feed (FeedUndos::ItemUse, FeedUndos::WeaponSwap)
    def record(event_key, item, **undo_details)
      ChatMessage.record_event(@game_table, event_key, **undo_details,
                               fighter: @token.displayed_name, item: item.name, fighter_token_id: @token.id,
                               item_id: item.id, turn_action: @turn_action)
    end
  end
end
