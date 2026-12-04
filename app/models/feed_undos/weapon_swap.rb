module FeedUndos
  # A weapon drawn or stowed on a turn, undone by the game master (TurnItems::WeaponSwap, decisions of 4 December): the
  # action of the turn comes back, and the weapon goes back where it was (in hand, or in the bag), its attack with it
  class WeaponSwap < Base
    EVENT_KEYS = %w[weapon_drawn weapon_stowed].freeze
    SCOPE = "game_rooms.chat.undo.weapon_swap".freeze

    def self.question(line)
      params = line.event_params
      key = line.event_key == "weapon_drawn" ? "drawn" : "stowed"
      ["#{SCOPE}.#{key}", { fighter: params["fighter"], item: params["item"], turn_action: turn_action_label(line) }]
    end

    private

    def put_back
      fighter = locked_token("fighter_token_id")
      undo_the_line
      give_back_the_action(fighter)
      return Result.new(fighter:) unless fighter

      weapon = fighter.character.inventory_items.lock.find_by(id: @params["item_id"])
      weapon&.equip(@line.event_key == "weapon_stowed")
      Result.new(fighter:, character: fighter.character)
    end
  end
end
