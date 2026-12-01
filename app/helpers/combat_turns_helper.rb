module CombatTurnsHelper
  DEFAULT_INITIATIVE_SIDES = 20

  def combat_initiative_sides(game_table)
    game_table.dice_rolls.dig("initiative", "sides") || DEFAULT_INITIATIVE_SIDES
  end

  # During a preparation with initiative, the order of the rolls (those who rolled first, the highest first); else
  # the order of the strip at rest
  def combat_shown_groups(game_room)
    turn_by_turn = game_room.game_table.turn_by_turn
    rolling = turn_by_turn&.preparing? && turn_by_turn.with_initiative
    rolling ? room_combat_strip.groups : room_combat_strip.resting_groups
  end

  def combat_awaited?(game_room, group)
    turn_by_turn = game_room.game_table.turn_by_turn
    token = group.fighters.first.token
    return false unless turn_by_turn&.preparing? && turn_by_turn.with_initiative && group.side == :player

    token&.turn_position.present? && token.initiative.nil?
  end

  def combat_players_awaited?(game_room)
    room_combat_strip.groups.any? { |group| combat_awaited?(game_room, group) }
  end
end
