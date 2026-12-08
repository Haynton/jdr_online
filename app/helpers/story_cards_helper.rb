# The card of a player in the middle of the bottom of the room while no turn by turn runs (the narration, decision of
# 4 December, mockup docs/prototypes/turn-actions.html): their character always at the same place, the rest of the
# party around it, half on each side
module StoryCardsHelper
  # A value on the line of the name: smaller than the numbers of « Ma fiche », three of them beside the name
  STAT_VALUE_CLASSES = "text-xl leading-tight font-extrabold tabular-nums".freeze
  # Out of the turns, the turn card (situation :free): the line under the name, « Hors combat » in its foot
  SUBTITLE_CLASSES = "mt-0.5 truncate text-xs text-muted".freeze

  # The panels the card opens, in this order, when the room offers them (game_rooms/_toolbar opens the same; decision
  # of Anthony, 4 December: from 768 px the card takes them over from the bar). On the player's turn, the spells give
  # way to the squares of the turn, « Objets » and « Sorts » (game_rooms/turn_panel/_drawers)
  # « Ma fiche » has its square too, beside its portrait (decision of Anthony, 4 December: taken away while the card
  # was 424 px wide, as it pushed « Fin de tour » onto a line of its own; back once the card was 512 px, « il manque
  # l'icône Ma fiche »)
  # (decision of Anthony, 5 December: the inventory is a tab of the window « Ma fiche »; its square is back on 6
  # December, « il manque une icône d'inventaire », and opens the window on that tab)
  STORY_CARD_PANELS = %w[character spells rules dice].freeze
  INVENTORY_TAB = "inventory".freeze
  TURN_GIVEN_PANELS = %w[spells].freeze
  # Its small squares, of one hue each, like the buttons of a video game (Anthony, 8 December), in the tones of the
  # theme (PlayerTurnCardVerbsHelper::HUD_TONES)
  SQUARE_SHAPE_CLASSES = %w[
    size-9 shrink-0 cursor-pointer items-center justify-center rounded-lg
    transition hover:brightness-110 focus-visible:outline-2 focus-visible:outline-offset-2
    focus-visible:outline-focus-ring
  ].join(" ").freeze
  SQUARE_COLOR_CLASSES = {
    "character" => PlayerTurnCardVerbsHelper::HUD_TONES[:sheet], INVENTORY_TAB => PlayerTurnCardVerbsHelper::HUD_TONES[:inventory],
    "spells" => PlayerTurnCardVerbsHelper::HUD_TONES[:spells], "rules" => PlayerTurnCardVerbsHelper::HUD_TONES[:rules],
    "dice" => PlayerTurnCardVerbsHelper::HUD_TONES[:dice]
  }.freeze

  # The place of the player's own character in the strip, out of the turns; nil for the game master
  def story_card_group(game_room)
    return if game_room.game_master? || combat_turn_by_turn?(game_room)

    combat_own_group(game_room)
  end

  # Out of the turns (the narration): the turn card, :free, without the economy of the turn
  def player_story_card_situation(character)
    character.death_saves_settings && character.at_zero_hit_points? ? :down : :free
  end

  def story_card_panels(game_room, on_turn: false)
    panels = STORY_CARD_PANELS.select { |panel| game_room.panels.include?(panel) && !game_room.coming_soon?(panel) }
    on_turn ? panels - TURN_GIVEN_PANELS : panels
  end

  # Out of a fight, the squares of the panels with « Inventaire » after « Ma fiche », when the sheet has that tab
  def story_card_squares(game_room)
    panels = story_card_panels(game_room)
    return panels unless panels.include?("character") && game_room.sheet_tabs.include?(INVENTORY_TAB)

    panels.dup.insert(panels.index("character") + 1, INVENTORY_TAB)
  end

  # Out of a fight, « Sorts » opens the deck of the spells above the card (game_rooms/_spell_deck), not the panel;
  # « Inventaire » the window « Ma fiche » on its tab
  def story_card_square_partial(panel)
    return "game_rooms/spell_deck_button" if panel == SpellDecksHelper::DECK_PANEL
    return "game_rooms/sheet_tab_button" if panel == INVENTORY_TAB

    "game_rooms/card_panel_button"
  end

  # shown: false for « Sorts », which its partial shows with JavaScript only (hidden scripted:inline-flex)
  def story_card_square_classes(panel, shown: true)
    "#{'inline-flex' if shown} #{SQUARE_SHAPE_CLASSES} #{SQUARE_COLOR_CLASSES.fetch(panel)}".strip
  end

  def story_card_deck?(game_room)
    story_card_panels(game_room).include?(SpellDecksHelper::DECK_PANEL)
  end

  def story_card_badges_id(character)
    "character-#{character.id}-story-badges"
  end

  # The yes or no granted in play that are on (the inspiration), by their labels: badges beside the name
  def story_card_granted_labels(character)
    character.play_switch_fields.select { |field| character.switched_on?(field) }.pluck("label")
  end

  # Its hit points among the values: the short label of their field, « 23 », what is left from 0 to 100 (their colour
  # says how far from the maximum, decision of Anthony, 5 December: « juste la valeur actuelle suffit »; the maximum
  # is in « Ma fiche »); nil for a template without
  def story_card_hit_points(character)
    points = character.hit_points
    return unless points && points["max"].positive?

    field = character.hit_points_field
    { short_label: field["abbreviation"] || field["label"], label: field["label"],
      value: points["current"].to_s, percent: character.hit_points_percent }
  end

  # The numbers of the hit points in the colour of their bar (hit_points_bar_color): green above half, red at half
  # or under
  def hit_points_text_color(percent)
    percent.to_i > CombatStripHelper::HEALTHY_ABOVE_PERCENT ? "text-health" : "text-error-ink"
  end
end
