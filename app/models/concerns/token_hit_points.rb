# The hit points of the creature a token puts in a fight, saved (decision of Anthony, 2 December: an NPC or an enemy
# has its hit points like a player). They live in the sheet of its character, which follows it from a map to another:
# one creature, one sheet (docs/fiches-creatures.md, each goblin has its own). The field is the template's, the one
# that takes the damage (receives_damage), never found by its key. Changed by the game master (GameTables::
# BoardTokens::HitPointsController), never under 0 nor over the maximum
module TokenHitPoints
  extend ActiveSupport::Concern
  # Its conditions with them: on its character too (conditions_holder)
  include FighterConditions

  def hit_points
    field = hit_points_field
    value = character.sheet.to_h[field["key"]] if field
    value if value.is_a?(Hash) && value["max"].to_i.positive?
  end

  # What is left of them, from 0 to 100: the ring of the portrait, the bar of the quick sheet
  def hit_points_percent
    points = hit_points
    (100.0 * points["current"].to_i / points["max"].to_i).round if points
  end

  def change_hit_points(delta)
    points = hit_points
    return unless points

    current = (points["current"].to_i + delta).clamp(0, points["max"].to_i)
    character.sheet = character.sheet.merge(hit_points_field["key"] => points.merge("current" => current))
  end

  def save_hit_points
    character.save
  end

  # The sheet the creature plays with, where its hit points are: its character's. Its quick sheet reads it
  # (CreatureQuickSheetsHelper)
  def sheet_in_play
    character.sheet.to_h
  end

  # Who keeps the conditions of the creature, with its hit points (FighterConditions)
  def conditions_holder
    character
  end

  # Its label on the card of its turn for the game master (game_rooms/_game_master_turn_card_stats)
  def hit_points_field
    character.game_table.npc_sheet_fields.find { |field| field["receives_damage"] }
  end

  private

  def conditions_game_table
    character.game_table
  end
end
