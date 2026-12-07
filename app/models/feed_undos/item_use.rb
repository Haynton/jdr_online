module FeedUndos
  # An item used undone: its action of the turn, the hit points it gave back, and an item used up back in the bag
  class ItemUse < Base
    EVENT_KEYS = %w[item_used].freeze
    SCOPE = "game_rooms.chat.undo.item_use".freeze

    def self.question(line)
      params = line.event_params
      key = params["consumed"] ? "consumed" : "question"
      ["#{SCOPE}.#{key}", { fighter: params["fighter"], item: params["item"], turn_action: turn_action_label(line) }]
    end

    private

    def put_back
      fighter = locked_token("fighter_token_id")
      undo_the_line
      give_back_the_action(fighter)
      character = fighter&.character&.lock!
      healed = take_back_the_healed(character)
      return Result.new(fighter:, character:, healed:) unless character && @params["consumed"]

      give_back_the_item(character)
      Result.new(fighter:, character:, healed:)
    end

    def give_back_the_item(character)
      item = character.inventory_items.lock.find_by(id: @params["item_id"])
      return item.update!(quantity: item.quantity + 1) if item

      character.inventory_items.create!(@params["item_copy"]) if @params["item_copy"]
    end
  end
end
