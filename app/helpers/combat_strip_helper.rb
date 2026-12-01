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

  # The number of a numbered creature (« Guerrier gobelin 2 » is 2), 1 for the first of a kind that has others
  def combat_fighter_number(group)
    return unless group.side == :enemy

    number = group.name[/\s(\d+)\z/, 1]
    return number if number

    "1" if room_combat_strip.groups.any? { |other| other.name.start_with?("#{group.name} ") }
  end

  # The initiative of a fighter on the strip (in development only, GameRoom.preview_features?), only for a template
  # that declares one (dice_rolls.initiative: « Plateau libre » has none) and once it is rolled (Anthony's report of
  # 1 December: « INIT. 5 » drawn at random on its quick sheet)
  def combat_initiative_shown?(game_table, group = nil)
    return false unless GameRoom.preview_features? && game_table.dice_rolls["initiative"].present?

    group.nil? || !group.initiative.nil?
  end

  # The name of a portrait, with its initiative when the strip shows one (« Elowen, initiative 13 »)
  def combat_portrait_label(game_room, group)
    return group.name unless combat_initiative_shown?(game_room.game_table, group)

    t("game_rooms.combat_strip.portrait", name: group.name, initiative: group.initiative)
  end

  # The same, for combat_strip_controller.js, which fills it after each roll of initiative: the name alone without
  # an initiative shown
  def combat_portrait_label_template(game_room)
    return "__NAME__" unless combat_initiative_shown?(game_room.game_table)

    t("game_rooms.combat_strip.portrait", name: "__NAME__", initiative: "__INITIATIVE__")
  end

  def combat_portrait_classes(group)
    PORTRAIT_SIDE_CLASSES.fetch(group.side)
  end

  def combat_initials(name)
    name.to_s.sub(/\s+\d+\z/, "").split.first(2).map { |word| word[0] }.join.upcase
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

  # The choices shown under the name of a player (Anthony's request: the class and the species only), precise fields
  SUBTITLE_FIELD_KEYS = %w[class species].freeze

  # Under the name in the quick sheet: the class and the species of a player's character, then what the table gives
  # (its level: « Druide · Elfe · Niveau 3 »), « PNJ » or « Ennemi » for a creature
  def combat_fighter_subtitle(fighter)
    return t("game_tables.npcs.kinds.#{fighter.character.kind}") unless fighter.side == :player

    character = fighter.character
    choices = character.sheet_fields.select { |field| SUBTITLE_FIELD_KEYS.include?(field["key"]) }.filter_map do |field|
      value = character.sheet[field["key"]]
      class_levels_text(character, field) || (FieldTypes.of(field).summary_text(value, field) if value.present?)
    end
    (choices + combat_table_values(character)).join(" · ")
  end

  # The skill whose passive score the game master compares in secret (10 + its bonus). First version, written for D&D
  # like the armour class: the template will declare it
  PASSIVE_SKILL_KEY = "perception".freeze
  PASSIVE_SCORE_BASE = 10
  # Above half of its hit points, a bar in green; at half or under, in red (hit_points_bar_color)
  HEALTHY_ABOVE_PERCENT = 50

  # Beside the armour class in the quick sheet of a player's character (decision of 26 November: what the game master
  # needs): its speed, its passive perception
  def combat_player_stats(character, computed)
    stats = own_quick_stats(character, computed, keys: %w[speed])
    bonus = computed[:values][PASSIVE_SKILL_KEY]
    return stats unless bonus

    stats << { short_label: t("game_rooms.combat_strip.passive_short"), label: t("game_rooms.combat_strip.passive"),
               value: PASSIVE_SCORE_BASE + bonus }
  end

  # The values the table gives (the level), « Niveau 3 »
  def combat_table_values(character)
    character.sheet_fields.select { |field| field["from_table"] }.filter_map do |field|
      value = character.sheet[field["key"]]
      "#{field['label']} #{value}" if value.present?
    end
  end

  def combat_gauge_percent(gauge)
    (100.0 * gauge[:current] / gauge[:max]).round
  end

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
