# The hit points of the creature a token puts in a fight, saved (decision of Anthony, 2 December: an NPC or an enemy has
# its hit points like a player). They live in the sheet of its character, which follows it from a map to another: one
# creature, one sheet (docs/fiches-creatures.md, each goblin has its own). The field is the template's, the one that
# takes the damage (receives_damage), never found by its key. Changed by the game master (GameTables::
# BoardTokens::HitPointsController), never under 0 nor over the maximum. Its temporary hit points as the rules say
# (decision of Anthony, 5 December: « on suit les règles »), where the template has them (absorbs_damage_for, the same
# field as a player's): a loss takes them first, a gain never gives any, set by the game master. Written once, by its
# character
module TokenHitPoints
  extend ActiveSupport::Concern

  included do
    # Its character keeps them, as a player's (CharacterVitals reads the fields of the sheet of the NPCs for it): the
    # tab « En jeu » of its window changes them there, placed on the board or not (decision of Anthony, 5 December)
    delegate :change_hit_points, :hit_points_field, :temporary_hit_points, :temporary_hit_points_field,
             :change_temporary_hit_points, to: :character
  end

  def hit_points
    points = character.hit_points
    points if points && points["max"].to_i.positive?
  end

  # What is left of them, from 0 to 100: the ring of the portrait, the bar of the quick sheet
  def hit_points_percent
    character.hit_points_percent if hit_points
  end

  def save_hit_points
    character.save
  end

  # The sheet the creature plays with, where its hit points are: its character's. Its quick sheet reads it
  # (CreatureQuickSheetsHelper)
  def sheet_in_play
    character.sheet.to_h
  end

  # Who keeps the conditions of the creature, with its hit points (FighterConditions): its character, the token none
  def conditions_holder
    character
  end
end
