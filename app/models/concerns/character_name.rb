# Two player characters of a table never share a name, nor take the one of the game master (decision of 1 December,
# after Julien's review): compared without the case nor the accents (PlayedName), « /mp Élise » in the chat always
# finds one person. Checked when the name changes only: a character saved before the rule keeps working (its hit
# points, its spells)
module CharacterName
  extend ActiveSupport::Concern

  included do
    validate :name_free_at_table, if: -> { pc? && name.present? && name_changed? }
  end

  private

  def name_free_at_table
    return errors.add(:name, :reserved) if PlayedName.reserved?(name)

    others = game_table.characters.pc.where.not(id: id).pluck(:name)
    errors.add(:name, :taken_at_table) if others.any? { |other| PlayedName.key(other) == PlayedName.key(name) }
  end
end
