module GameRoomInitiativeHelper
  INITIATIVE_PROMPT_ID = "game-room-initiative-prompt".freeze
  # The window keeps its height once rolled (Anthony, 8 December): the place of the die rolled and its total, and two
  # lines of text, before as after
  DICE_AREA_CLASSES = "my-4 flex h-44 w-full flex-col items-center justify-center".freeze
  TEXT_CLASSES = "mb-4 flex min-h-10 items-center text-sm text-muted".freeze

  # The rule of the template the window shows: its label and its die
  def initiative_prompt_rule(game_table)
    game_table.dice_rolls["initiative"]
  end

  # Without dice typed by hand, the window says nothing of a real die
  def initiative_prompt_intro(game_table)
    return t("game_rooms.initiative_prompt.intro") if game_table.manual_dice_rolls?

    t("game_rooms.initiative_prompt.intro_roll_here")
  end

  # The bonus the server adds to the die of this player's character
  def initiative_prompt_modifier(game_table, participation)
    DiceRolls::InitiativeModifier.new(initiative_prompt_rule(game_table)).of(participation.character)
  end

  # The die rolled, for the dice of the site (shared/_dice_roll_card)
  def initiative_prompt_animation(result)
    { "dice" => result.dice, "kept" => result.kept, "total" => result.total, "sides" => result.sides,
      "bonus" => result.bonus }
  end

  def initiative_prompt_awaited?(game_room)
    !game_room.game_master? && TurnByTurns::PlayerInitiative.new(game_room.participation).awaited?
  end
end
