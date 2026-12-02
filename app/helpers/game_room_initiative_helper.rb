module GameRoomInitiativeHelper
  INITIATIVE_PROMPT_ID = "game-room-initiative-prompt".freeze

  # The rule of the template the window shows: its label and its die
  def initiative_prompt_rule(game_table)
    game_table.dice_rolls["initiative"]
  end

  # Without dice typed by hand, the window says nothing of a real die
  def initiative_prompt_intro(game_table)
    return t("game_rooms.initiative_prompt.intro") if game_table.manual_dice_rolls?

    t("game_rooms.initiative_prompt.intro_roll_here")
  end

  def initiative_prompt_awaited?(game_room)
    !game_room.game_master? && TurnByTurns::PlayerInitiative.new(game_room.participation).awaited?
  end
end
