# The strip of the fighters of the game room (CombatStrip, game_rooms/_combat_strip): its portraits by side,
# what each person may see (the game master everything and the quick sheets; a player never the hit points of an NPC or
# an enemy, and their own place opens their panel « Ma fiche »)
module CombatStripHelper
  # The gold line under the square portrait of the one who plays, lifted over it
  PLAYING_NOW_CLASSES = %w[
    pointer-events-none absolute bottom-0 left-1/2 h-0.5 w-6 -translate-x-1/2 rounded-full bg-brass
  ].join(" ").freeze
  # The color of its token on the board (decision of Anthony, 6 December)
  PORTRAIT_SIDE_CLASSES = {
    player: "bg-player-token text-token-letters", npc: "bg-npc-token text-token-letters",
    enemy: "bg-enemy-token text-token-letters"
  }.freeze

  def room_combat_strip
    @room_combat_strip ||= CombatStrip.new(@game_room)
  end

  def combat_fighter_number(group)
    group.fighters.first.token&.shown_number
  end

  # Only when several creatures of its name were put on the map (BoardToken#letter): no badge otherwise, like on the
  # board
  def combat_fighter_letter(game_room, group)
    token = group.fighters.first.token
    token.letter if game_room.game_master? && token
  end

  def combat_hidden_from_players?(group)
    group.fighters.first.token&.hidden? || false
  end

  def combat_portrait_classes(group)
    PORTRAIT_SIDE_CLASSES.fetch(group.side)
  end

  # The color of the side of a character, outside the strip (characters/_avatar, initials: true)
  def character_side_classes(character)
    PORTRAIT_SIDE_CLASSES.fetch(CombatStrip.side_of(character))
  end

  # Like a token on the board (initialsOf, map_editor/token_renderer.js): « Guerrier gobelin » gives « GG »,
  # « Aubergiste » « AU »; the number of a numbered creature is shown apart
  def combat_initials(name)
    words = name.to_s.sub(/\s+\d+\z/, "").split
    return words.first(2).map { |word| word[0] }.join.upcase if words.size > 1

    (words.first || "?")[0, 2].upcase
  end

  # At 0 hit points, dying or defeated (Character#down?): a skull over its portrait, for everyone, like its token on the
  # board
  def combat_down?(group)
    group.fighters.first.character.down?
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
    return false if game_room.game_master? || combat_shared_by_the_players?(game_room)

    group.fighters.any? { |fighter| fighter.character.participation_id == game_room.participation.id }
  end

  # The row drawn once for all the players (TurnByTurns::StripSender): a participation of no one, never saved, so that
  # no place is anyone's own; each page makes its own portrait an opener (own_portrait_controller.js)
  def combat_shared_by_the_players?(game_room)
    game_room.participation.new_record?
  end

  # The participation of the player whose character holds this place; nil for a creature
  def combat_place_owner_id(group)
    group.fighters.filter_map { |fighter| fighter.character.participation_id }.first if group.side == :player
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

  # The number of hit points the game master types (game_rooms/vitals/_typed_hit_points): a field of 32 px, like the
  # buttons of a row beside it
  TYPED_HIT_POINTS_INPUT_CLASSES = [
    "h-8 rounded-lg border border-transparent bg-field px-2.5 text-xs text-ink tabular-nums placeholder:text-muted",
    "hover:border-field-line focus:border-ink focus:outline-none", *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze

  # Above half of its hit points, a bar in green; at half or under, in red (hit_points_bar_color)
  HEALTHY_ABOVE_PERCENT = 50

  # The bar of the hit points green above half of them, red at half or under (decision of 1 December: green and red
  # only; half, the « bloodied » of the game). The colors in full: Tailwind reads them here
  def hit_points_bar_color(percent)
    percent.to_i > HEALTHY_ABOVE_PERCENT ? "bg-health" : "bg-error-ink"
  end

  def combat_attack_text(attack)
    to_hit = attack["to_hit"].to_i
    ["#{attack['name']} #{to_hit.negative? ? to_hit : "+#{to_hit}"}", attack["damage"], attack["range"],
     attack["mastery"]].compact_blank
  end
end
