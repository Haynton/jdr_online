# A level given or reached: the call « level waiting » of « Ma fiche » to its player, the button « Donner le niveau »
# of its window to the game master, each drawn again by morphing (the room never reloads for it)
class LevelGrantSender
  LEVEL_UP_CALL_ID = "game-room-level-up-call".freeze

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
