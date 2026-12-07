# The inventory of a player's character changed by someone else (a gift, a handover, the game master): drawn again in
# their room as their own change draws it (OwnInventoryItem#redraw_inventory): by morphing, a window open in it kept
class InventorySender
  INVENTORY_ID = "game-room-inventory".freeze

  def self.current_streams(game_room, _shown)
    return [] unless game_room.own_character&.pc?

    [{ action: :replace, target: INVENTORY_ID, method: :morph, partial: "game_rooms/panels/inventory",
       locals: { game_room: } }]
  end

  def initialize(character)
    @character = character
  end

  def to_its_player
    participation = @character.participation
    return unless @character.pc? && participation

    game_table = @character.game_table
    game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_replace_to(game_table, participation,
                                                 target: INVENTORY_ID, attributes: { method: :morph },
                                                 partial: "game_rooms/panels/inventory",
                                                 locals: { game_room: GameRoom.new(participation) })
    end
  end
end
