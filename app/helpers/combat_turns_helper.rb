module CombatTurnsHelper
  DEFAULT_INITIATIVE_SIDES = 20

  def combat_initiative_sides(game_table)
    game_table.dice_rolls.dig("initiative", "sides") || DEFAULT_INITIATIVE_SIDES
  end

  # During a turn by turn, the fighters in the order saved on their tokens (TurnByTurns::Order), and those out of the
  # fight (a hidden token, a player without a token on the map); else everyone at rest, nobody out of the fight
  def combat_order_parts(game_room)
    groups = room_combat_strip.resting_groups
    return [groups, []] unless game_room.game_table.turn_by_turn

    in_fight, out_of_fight = groups.partition { |group| combat_turn_position(group) }
    [in_fight.sort_by { |group| combat_turn_position(group) }, out_of_fight]
  end

  def combat_current_token_id(game_room)
    game_room.game_table.turn_by_turn&.current_board_token_id
  end

  def combat_current?(game_room, group)
    current = game_room.game_table.turn_by_turn&.current_board_token_id
    current.present? && group.fighters.first.token&.id == current
  end

  def combat_running?(game_room)
    game_room.game_table.turn_by_turn&.running? || false
  end

  # The creatures stay hidden from the players during the preparation: they see them once the turns run (« Prêt »)
  def combat_place_hidden?(game_room, group)
    group.side != :player && !game_room.game_master? && !combat_running?(game_room)
  end

  def combat_turn_position(group)
    group.fighters.first.token&.turn_position
  end

  # A player whose roll of initiative the turn by turn waits for (TurnByTurns::AwaitedInitiative): during the
  # preparation, or come as a reinforcement during the turns, which pause meanwhile
  def combat_awaited?(game_room, group)
    token = group.fighters.first.token
    return false unless group.side == :player
    return false unless TurnByTurns::AwaitedInitiative.new(game_room.game_table).awaiting_rolls?

    token&.turn_position.present? && token.initiative.nil?
  end

  def combat_players_awaited?(game_room)
    room_combat_strip.groups.any? { |group| combat_awaited?(game_room, group) }
  end
end
