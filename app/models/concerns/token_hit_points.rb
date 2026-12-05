# The hit points of the creature a token puts in a fight, saved (decision of Anthony, 2 December: an NPC or an enemy
# has its hit points like a player). A copy keeps its own, in the sheet copied on its token when it was put on the
# map (BoardToken#copy_character_sheet): each goblin is hurt apart. A character one of a kind has one token a map, and
# keeps them in its own sheet, which follows it from a map to another. The field is the template's, the one that takes
# the damage (receives_damage), never found by its key. Changed by the game master (GameTables::BoardTokens::
# HitPointsController), never under 0 nor over the maximum
module TokenHitPoints
  extend ActiveSupport::Concern
  # Its conditions with them: on the same holder (conditions_holder)
  include FighterConditions

  def hit_points
    field = hit_points_field
    value = sheet_holder.sheet.to_h[field["key"]] if field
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
    sheet_holder.sheet = sheet_holder.sheet.merge(hit_points_field["key"] => points.merge("current" => current))
  end

  def save_hit_points
    sheet_holder.save
  end

  # The sheet the creature plays with, where its hit points are: its token's copy, or its character's for a character
  # one of a kind. Its quick sheet reads it (CreatureQuickSheetsHelper)
  def sheet_in_play
    sheet_holder.sheet.to_h
  end

  # Who keeps the conditions of the creature, with its hit points (FighterConditions)
  def conditions_holder
    sheet_holder
  end

  # Its label on the card of its turn for the game master (game_rooms/_game_master_turn_card_stats)
  def hit_points_field
    character.game_table.npc_sheet_fields.find { |field| field["receives_damage"] }
  end

  private

  def conditions_game_table
    character.game_table
  end

  def sheet_holder
    character.one_of_a_kind? ? character : self
  end
end
