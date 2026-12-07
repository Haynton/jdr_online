# A level given or reached: the call « level waiting » of « Ma fiche » to its player, the button « Donner le niveau »
# of its window to the game master, each drawn again by morphing (the room never reloads for it)
class LevelGrantSender
  LEVEL_UP_CALL_ID = "game-room-level-up-call".freeze

  # The call of a player to make their level; for the game master, the level given in the window of each character
  def self.current_streams(game_room, _shown)
    game_table = game_room.game_table
    return game_master_streams(game_table) if game_room.game_master?

    character = game_room.own_character
    return [] unless character

    [{ action: :update, target: LEVEL_UP_CALL_ID, method: :morph, partial: "game_rooms/level_up_call",
       locals: { character:, game_table: } }]
  end

  def self.game_master_streams(game_table)
    game_table.characters.pc.complete.map do |character|
      { action: :update, target: ApplicationController.helpers.level_grant_id(character), method: :morph,
        partial: "game_rooms/level_grant", locals: { character:, game_table: } }
    end
  end
  private_class_method :game_master_streams

  def initialize(character)
    @character = character
    @game_table = character.game_table
  end

  def to_its_player
    participation = @character.participation
    return unless participation

    send_to(participation, target: LEVEL_UP_CALL_ID, partial: "game_rooms/level_up_call")
  end

  def to_game_master
    target = ApplicationController.helpers.level_grant_id(@character)
    send_to(GameTableChannel::GAME_MASTER_AUDIENCE, target:, partial: "game_rooms/level_grant")
  end

  private

  def send_to(audience, target:, partial:)
    @game_table.in_its_language do
      Turbo::StreamsChannel.broadcast_update_to(@game_table, audience, target:, partial:,
                                                                       attributes: { method: :morph },
                                                                       locals: { character: @character,
                                                                                 game_table: @game_table })
    end
  end
end
