# The card of a player in the middle of the bottom of the room while no turn by turn runs (the narration, decision of
# 4 December, mockup docs/prototypes/turn-actions.html): their character always at the same place, the rest of the
# party around it, half on each side
module StoryCardsHelper
  # The panels the card opens, in this order, when the room offers them (game_rooms/_toolbar opens the same)
  STORY_CARD_PANELS = %w[character spells inventory dice].freeze

  # The place of the player's own character in the strip, out of the turns; nil for the game master
  def story_card_group(game_room)
    return if game_room.game_master? || combat_turn_by_turn?(game_room)

    combat_own_group(game_room)
  end

  def story_card_panels(game_room)
    STORY_CARD_PANELS.select { |panel| game_room.panels.include?(panel) && !game_room.coming_soon?(panel) }
  end

  # The rest of the party: the first half on the left of the card, the others on its right
  def story_card_sides(groups, own_group)
    party = groups - [own_group]
    party.partition.with_index { |_group, index| index < party.size / 2 }
  end

  # The gold box and the values of a fight under the name, as in « Ma fiche » (own_quick_stats)
  def story_card_stats(character)
    own_quick_stats(character, character.computed_sheet_values)
  end

  def story_card_stats_id(character)
    "character-#{character.id}-story-stats"
  end
end
