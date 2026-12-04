# The strip of the fighters of the game room (CombatStrip, game_rooms/_combat_strip): its portraits by side,
# what each person may see (the game master everything and the quick sheets; a player never the hit points of an NPC or
# an enemy, and their own place opens their panel « Ma fiche »)
module CombatStripHelper
  PORTRAIT_SIDE_CLASSES = {
    player: "bg-success-bg text-success-ink", npc: "bg-primary-soft text-primary-soft-ink",
    enemy: "bg-error-bg text-error-ink"
  }.freeze

  def room_combat_strip
    @room_combat_strip ||= CombatStrip.new(@game_room)
  end

  def combat_fighter_number(group)
    group.fighters.first.token&.shown_number
  end

  # A player's token has no letter (placement 0 gives an empty one): no badge, like on the board
  def combat_fighter_letter(game_room, group)
    token = group.fighters.first.token
    token.letter.presence if game_room.game_master? && token
  end

  def combat_hidden_from_players?(group)
    group.fighters.first.token&.hidden? || false
  end

  def combat_portrait_classes(group)
    PORTRAIT_SIDE_CLASSES.fetch(group.side)
  end

  # Like a token on the board (initialsOf, map_editor/token_renderer.js): « Guerrier gobelin » gives « GG »,
  # « Aubergiste » « AU »; the number of a numbered creature is shown apart
  def combat_initials(name)
    words = name.to_s.sub(/\s+\d+\z/, "").split
    return words.first(2).map { |word| word[0] }.join.upcase if words.size > 1

    (words.first || "?")[0, 2].upcase
  end

  # Its picture when it has one, like its token on the board; else its initials
  def combat_picture?(group)
    group.fighters.first.character.avatar.attached?
  end

  def combat_gauge_shown?(game_room, group)
    game_room.game_master? || group.side == :player
  end

  # The place of a player's own character: its portrait opens the panel « Ma fiche »
  def combat_own_place?(game_room, group)
    return false if game_room.game_master?

    group.fighters.any? { |fighter| fighter.character.participation_id == game_room.participation.id }
  end

  # The place of a player's own character in the strip (the panel « Ma fiche »), nil for the game master
  def combat_own_group(game_room)
    room_combat_strip.groups.find { |group| combat_own_place?(game_room, group) }
  end

  # What is left of the gauges of a group, from 0 to 100: the ring around its portrait
  def combat_group_percent(group)
    gauges = group.fighters.filter_map(&:gauge)
    return if gauges.empty?

    (100.0 * gauges.sum { |gauge| gauge[:current] } / gauges.sum { |gauge| gauge[:max] }).round
  end

  # Above half of its hit points, a bar in green; at half or under, in red (hit_points_bar_color)
  HEALTHY_ABOVE_PERCENT = 50

  def combat_gauge_percent(gauge)
    (100.0 * gauge[:current] / gauge[:max]).round
  end

  # The bar of the hit points green above half of them, red at half or under (decision of 1 December: green and red
  # only; half, the « bloodied » of the game). The colors in full: Tailwind reads them here
  def hit_points_bar_color(percent)
    percent.to_i > HEALTHY_ABOVE_PERCENT ? "bg-health" : "bg-error-ink"
  end

  # The same colours for the contour of a square portrait (game_rooms/_combat_bar), drawn by a stroke
  def hit_points_stroke_color(percent)
    percent.to_i > HEALTHY_ABOVE_PERCENT ? "stroke-health" : "stroke-error-ink"
  end

  def combat_attack_text(attack)
    to_hit = attack["to_hit"].to_i
    ["#{attack['name']} #{to_hit.negative? ? to_hit : "+#{to_hit}"}", attack["damage"], attack["range"],
     attack["mastery"]].compact_blank
  end

  # The buttons under an attack of a creature, in its quick sheet (game_rooms/_attack_list): « Toucher », then
  # « Dégâts » when its damage has dice to roll (CreatureDamage)
  def creature_attack_buttons(attack)
    name = attack["name"]
    buttons = [{ part: "hit", text: t("game_rooms.attack_list.hit"),
                 label: t("game_rooms.attack_list.hit_label", attack: name) }]
    return buttons unless CreatureDamage.parse(attack["damage"])

    buttons << { part: "damage", text: t("game_rooms.attack_list.damage"),
                 label: t("game_rooms.attack_list.damage_label", attack: name) }
  end

  # The characters of the players a creature may attack, nearest first, with their distance: the list « Cible » above
  # its attacks (game_rooms/_attack_list, TurnAttacks::CreatureTargets)
  def creature_attack_target_options(token)
    game_table = token.character.game_table
    TurnAttacks::CreatureTargets.new(token).call.map do |target|
      ["#{target.token.numbered_name} · #{turn_attack_distance_text(game_table, target.distance)}", target.token.id]
    end
  end

  def combat_full_sheet_link(game_room, fighter)
    character = fighter.character
    if fighter.side == :player
      link_to t("game_rooms.combat_strip.full_sheet"), game_table_character_sheet_path(game_room.game_table, character),
              class: "font-medium text-link hover:underline", data: character_sheet_dialog_link_data
    else
      link_to t("game_rooms.combat_strip.full_sheet"), edit_game_table_npc_path(game_room.game_table, character),
              class: "font-medium text-link hover:underline", data: npc_dialog_link_data
    end
  end
end
