# The conditions of a fighter of the game room (decision of Anthony, 2 December: saved, like its hit points): the keys
# of the conditions of the template (game_table.conditions: « blinded », « prone »), in the order they were added. On
# the character of a player and of an NPC one of a kind, on the token of a copy (BoardToken#conditions_holder). A key
# the template does not declare is refused; one already there is not added twice
module FighterConditions
  extend ActiveSupport::Concern

  included do
    validate :conditions_of_the_template
  end

  def add_condition(key)
    self.conditions = conditions + [key] unless conditions.include?(key)
  end

  def remove_condition(key)
    self.conditions = conditions - [key]
  end

  # The conditions of the template it has (key, label, description), for its chips
  def condition_entries
    declared = conditions_game_table.conditions.index_by { |condition| condition["key"] }
    conditions.filter_map { |key| declared[key] }
  end

  private

  # The table whose template declares the conditions (a token reads its character's: TokenHitPoints)
  def conditions_game_table
    game_table
  end

  def conditions_of_the_template
    return if conditions.blank?

    keys = conditions_game_table.conditions.pluck("key")
    errors.add(:conditions, :inclusion) unless (conditions - keys).empty?
  end
end
