module GameRoomInitiativeHelper
  INITIATIVE_PROMPT_ID = "game-room-initiative-prompt".freeze

  def initiative_prompt_awaited?(game_room)
    !game_room.game_master? && TurnByTurns::PlayerInitiative.new(game_room.participation).awaited?
  end
end
