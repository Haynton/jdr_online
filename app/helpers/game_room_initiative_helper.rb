module GameRoomInitiativeHelper
  INITIATIVE_PROMPT_ID = "game-room-initiative-prompt".freeze

  # The rule of the template the window shows: its label and its die
  def initiative_prompt_rule(game_table)
    game_table.dice_rolls["initiative"]
  end

  def initiative_prompt_awaited?(game_room)
    !game_room.game_master? && TurnByTurns::PlayerInitiative.new(game_room.participation).awaited?
  end
end
