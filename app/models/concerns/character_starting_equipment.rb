# The checks of the starting equipment of a player's character (decision of 28 November: a character went on without
# its items of choice, without picking the items or the gold, or with two magics on one sword, the second lost):
# - on its step (checks_starting_magic_items, set by its behavior) and at the end of the creation: a magic item that
#   fits its place, and never more magic on an item than the starting equipment holds of it;
# - when the player goes on from that step (going_on) and at the end of the creation, never on a draft saved in the
#   background where the player is still picking: an option picked for each list that offers some, each item « of
#   your choice » picked (CharacterSheets::StartingEquipment#missing_choices), each place of a magic item filled.
# The errors of the options go on their field, shown under its block; those of the magic items above their list
module CharacterStartingEquipment
  extend ActiveSupport::Concern

  included do
    validate :starting_magic_items_offered, if: -> { pc? && (checks_starting_magic_items || completing_creation?) }
    validate :starting_equipment_chosen, if: -> { pc? && (leaving_equipment_step? || completing_creation?) }
  end

  private

  def leaving_equipment_step?
    checks_starting_magic_items && going_on
  end

  def completing_creation?
    complete? && status_changed?
  end

  def starting_equipment_chosen
    CharacterSheets::StartingEquipment.new(self).missing_choices.each do |field, reason|
      errors.add(:"sheet.#{field['key']}", reason)
    end
    missing = magic_item_places.reject { |place| starting_magic_items.to_h[place.key].present? }
    return if missing.empty?

    places = missing.group_by(&:rarity).map { |rarity, held| "#{magic_item_rarity_label(rarity)} (#{held.size})" }
    errors.add(:starting_magic_items, :places_missing, places: places.to_sentence)
  end

  def starting_magic_items_offered
    starting_magic_items.to_h.each do |place_key, value|
      next if magic_item_offered_in?(place_key, value)

      place = magic_item_places.find { |candidate| candidate.key == place_key }
      errors.add(:starting_magic_items, :not_picked, rarity: magic_item_rarity_label(place&.rarity.to_s))
    end
    items_enchanted_too_often.each { |name| errors.add(:starting_magic_items, :enchanted_too_often, item: name) }
  end

  # The names of the items more magic goes on than the starting equipment holds of them
  def items_enchanted_too_often
    held = CharacterSheets::StartingEquipment.new(self).shown_items.group_by { |item| item.entry.key }
    enchanted_item_keys.tally.filter_map do |item_key, count|
      items = held[item_key].to_a
      next if count <= items.sum(&:count)

      items.first ? items.first.entry.name : item_key
    end
  end

  # The item each magic picked goes on (« weapon-plus-1~greatsword »: greatsword)
  def enchanted_item_keys
    starting_magic_items.to_h.values.filter_map { |value| value.split(CharacterHigherLevelEquipment::SEPARATOR, 2)[1] }
  end
end
