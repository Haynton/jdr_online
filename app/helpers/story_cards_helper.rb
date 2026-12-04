# The card of a player in the middle of the bottom of the room while no turn by turn runs (the narration, decision of
# 4 December, mockup docs/prototypes/turn-actions.html): their character always at the same place, the rest of the
# party around it, half on each side
module StoryCardsHelper
  # A value on the line of the name: smaller than the numbers of « Ma fiche », three of them beside the name
  STAT_VALUE_CLASSES = "text-xl leading-tight font-extrabold tabular-nums".freeze

  # The panels the card opens, in this order, when the room offers them (game_rooms/_toolbar opens the same; decision
  # of Anthony, 4 December: from 768 px the card takes them over from the bar). On the player's turn, the inventory
  # and the spells give way to the squares of the turn, « Objets » and « Sorts » (game_rooms/turn_panel/_drawers)
  # « Ma fiche » has its square too, beside its portrait (decision of Anthony, 4 December: taken away while the card
  # was 424 px wide, as it pushed « Fin de tour » onto a line of its own; back once the card was 512 px, « il manque
  # l'icône Ma fiche »)
  STORY_CARD_PANELS = %w[character inventory spells rules dice].freeze
  TURN_GIVEN_PANELS = %w[inventory spells].freeze

  # The place of the player's own character in the strip, out of the turns; nil for the game master
  def story_card_group(game_room)
    return if game_room.game_master? || combat_turn_by_turn?(game_room)

    combat_own_group(game_room)
  end

  def story_card_panels(game_room, on_turn: false)
    panels = STORY_CARD_PANELS.select { |panel| game_room.panels.include?(panel) && !game_room.coming_soon?(panel) }
    on_turn ? panels - TURN_GIVEN_PANELS : panels
  end

  # Out of a fight, « Sorts » opens the deck of the spells above the card (game_rooms/_spell_deck), not the panel
  def story_card_square_partial(panel)
    panel == SpellDecksHelper::DECK_PANEL ? "game_rooms/spell_deck_button" : "game_rooms/card_panel_button"
  end

  def story_card_deck?(game_room)
    story_card_panels(game_room).include?(SpellDecksHelper::DECK_PANEL)
  end

  # The rest of the party: the first half on the left of the card, the others on its right. Only what the strip shows
  # this player out of the turns (combat_groups_seen_by: the players, never the creatures of the board)
  def story_card_sides(game_room, own_group)
    party = combat_groups_seen_by(game_room) - [own_group]
    party.partition.with_index { |_group, index| index < party.size / 2 }
  end

  # Beside the gold box and the hit points, the one value of « Ma fiche » a turn needs on the card (decision of Anthony,
  # 4 December: the initiative, the hit dice or the proficiency were never read there): the speed the grid of the
  # template moves the tokens by (TokenMovement#speed_field); the others stay in « Ma fiche »
  def story_card_stats(character)
    speed_key = character.game_table.grid["speed_from"]
    own_quick_stats(character, character.computed_sheet_values, keys: [speed_key].compact)
  end

  def story_card_stats_id(character)
    "character-#{character.id}-story-stats"
  end

  def story_card_badges_id(character)
    "character-#{character.id}-story-badges"
  end

  # The yes or no granted in play that are on (the inspiration), by their labels: badges beside the name
  def story_card_granted_labels(character)
    character.play_switch_fields.select { |field| character.switched_on?(field) }.pluck("label")
  end

  # Its hit points among the values: the short label of their field, « 23/31 », what is left from 0 to 100; nil
  # for a template without
  def story_card_hit_points(character)
    points = character.hit_points
    return unless points && points["max"].positive?

    field = character.hit_points_field
    { short_label: field["abbreviation"] || field["label"], label: field["label"],
      value: "#{points['current']}/#{points['max']}", percent: character.hit_points_percent }
  end

  # The numbers of the hit points in the colour of their bar (hit_points_bar_color): green above half, red at half
  # or under
  def hit_points_text_color(percent)
    percent.to_i > CombatStripHelper::HEALTHY_ABOVE_PERCENT ? "text-health" : "text-error-ink"
  end
end
