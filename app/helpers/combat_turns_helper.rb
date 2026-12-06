module CombatTurnsHelper
  DEFAULT_INITIATIVE_SIDES = 20

  def combat_initiative_sides(game_table)
    game_table.dice_rolls.dig("initiative", "sides") || DEFAULT_INITIATIVE_SIDES
  end

  # During a turn by turn, the fighters in the order saved on their tokens (TurnByTurns::Order), and those out of the
  # fight (a hidden token, a player without a token on the map); else everyone at rest, nobody out of the fight
  def combat_order_parts(game_room)
    groups = combat_groups_seen_by(game_room)
    return [groups, []] unless game_room.game_table.turn_by_turn

    in_fight, out_of_fight = groups.partition { |group| combat_turn_position(group) }
    in_fight = in_fight.sort_by { |group| combat_turn_position(group) } unless combat_order_secret?(game_room)
    [in_fight, out_of_fight]
  end

  # A player learns the order and the creatures once the turns run (« Prêt »), never from the page before
  def combat_order_secret?(game_room)
    !game_room.game_master? && !combat_running?(game_room)
  end

  def combat_groups_seen_by(game_room)
    groups = room_combat_strip.resting_groups
    return groups unless combat_order_secret?(game_room)

    groups.select { |group| group.side == :player }
  end

  # With its fighters, or with nobody while a turn by turn goes on: the game master keeps « Fin du tour par tour »
  def combat_strip_shown?(game_room, groups)
    groups.any? || combat_turn_by_turn?(game_room)
  end

  def combat_turn_by_turn?(game_room)
    game_room.game_table.turn_by_turn.present?
  end

  # The state of the turn by turn (combat_strip_controller.js fades the rolls of reinforcements while the turns run)
  # and which turn it is (« Réduire » hides the quick sheet of the turn for this turn alone; room_board_controller.js
  # lets a player take only the token whose turn it is): none out of a turn by turn
  def combat_turn_data(game_room)
    turn_by_turn = game_room.game_table.turn_by_turn
    { combat_strip_state_value: turn_by_turn&.status.to_s, combat_strip_turn_value: combat_turn_key(turn_by_turn),
      current_token_id: turn_by_turn&.current_board_token_id }
  end

  # The round and the fighter whose turn it is (« 2-14 »)
  def combat_turn_key(turn_by_turn)
    return "" unless turn_by_turn&.running?

    "#{turn_by_turn.round}-#{turn_by_turn.current_board_token_id}"
  end

  # The line before the portraits: the round once the turns run; during the preparation, the rolls still awaited
  # (with them) or « Préparation »; none out of a turn by turn
  def combat_strip_status_text(game_room)
    turn_by_turn = game_room.game_table.turn_by_turn
    return unless turn_by_turn
    return t("game_rooms.combat_strip.round", count: turn_by_turn.round) if turn_by_turn.running?
    return t("game_rooms.combat_strip.preparing") unless turn_by_turn.with_initiative

    combat_waiting_text(combat_awaited_count(game_room))
  end

  def combat_waiting_text(awaited_count)
    return t("game_rooms.combat_strip.preparing_rolled") if awaited_count.zero?

    t("game_rooms.combat_strip.preparing_waiting", count: awaited_count)
  end

  def combat_awaited_count(game_room)
    room_combat_strip.groups.count { |group| combat_awaited?(game_room, group) }
  end

  # The game master drags the places of the order while a turn by turn goes on
  def combat_reordering?(game_room)
    game_room.game_master? && combat_turn_by_turn?(game_room)
  end

  # The token of a fighter, which the game master drags in the order; none out of the fight
  def combat_place_token_id(group)
    group.fighters.first.token.id if combat_turn_position(group)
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

  # The game master sees the initiatives while the order is set; once the turns run, only those of reinforcements that
  # have just rolled (fresh_rolls: their keys), for a moment (combat_strip_controller.js fades them away)
  def combat_shown_initiative(game_room, group, fresh_rolls: nil)
    return unless game_room.game_master?
    return group.initiative unless combat_running?(game_room)

    group.initiative if fresh_rolls.to_s.split.include?(group.key)
  end

  # The initiative of a fighter in its quick sheet, for a template that declares one (dice_rolls.initiative:
  # « Plateau libre » has none) and once it is rolled
  def combat_initiative_shown?(game_table, group)
    game_table.dice_rolls["initiative"].present? && !group.initiative.nil?
  end

  # The name of a portrait, with its initiative when the strip shows one (« Elowen, initiative 13 »)
  def combat_portrait_label(group, initiative)
    label = initiative ? t("game_rooms.combat_strip.portrait", name: group.name, initiative:) : group.name
    combat_down?(group) ? t("game_rooms.combat_strip.down", label:) : label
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
