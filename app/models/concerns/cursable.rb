# The curse of a magic item a character carries (decision of 28 November, SRD 5.2.1): written in its own value (the
# field the template names, character_fields.attunement: curse_from), never in its description, so the player doesn't
# read it until the game master reveals it. While it lasts, an item attuned or worn holds its bearer: its attunement
# can't be ended, it can't be taken off nor taken out. The game master lifts it (Remove Curse). Part of InventoryItem
module Cursable
  extend ActiveSupport::Concern

  # Its curse, written by its template; nil for an item without one
  def curse_text
    field = character.game_table.curse_field
    field && properties[field].presence
  end

  # Cursed until the game master lifts it
  def cursed?
    curse_text.present? && !curse_lifted
  end

  # The curse holds its bearer once it is attuned or worn
  def bound_by_curse?
    cursed? && (attuned || equipped)
  end

  # Whether the player reads its curse: revealed by the game master, or lifted
  def curse_known_to_player?
    curse_text.present? && (curse_revealed || curse_lifted)
  end

  def reveal_curse
    update!(curse_revealed: true)
  end

  # Remove Curse: the curse is known and no longer holds
  def lift_curse
    update!(curse_revealed: true, curse_lifted: true)
  end
end
