module FeedUndos
  # An item of the bag used on a turn, undone by the game master (TurnItems::Use, decisions of 4 December): the action
  # of the turn comes back, the hit points it gave back are taken back, and an item used up goes back into the bag: one
  # more, or the last one made again from the copy its line keeps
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
