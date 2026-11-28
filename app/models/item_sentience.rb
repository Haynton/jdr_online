# The form of the persona of a sentient magic item, filled by the game master in the game room (decision of 28
# November): its abilities (from 1 to 30), one entry of each trait of the template (character_fields.sentient_items),
# notes in its own words (its name, its languages, what its purpose aims at), and whether its bearer reads it
class ItemSentience
  include ActiveModel::Model

  ABILITY_RANGE = (1..30)
  NOTES_MAX_LENGTH = 2000

  attr_reader :declaration, :abilities, :traits, :notes, :shown

  validate :abilities_in_range, :traits_from_their_tables
  validates :notes, length: { maximum: NOTES_MAX_LENGTH }

  def initialize(declaration, values = {})
    @declaration = declaration
    values = values.to_h.stringify_keys
    @abilities = values["abilities"].to_h.stringify_keys.slice(*ability_keys)
                                    .transform_values { |score| Integer(score, exception: false) }
    @traits = values["traits"].to_h.stringify_keys.slice(*trait_keys).compact_blank
    @notes = values["notes"].to_s.strip.presence
    @shown = ActiveModel::Type::Boolean.new.cast(values["shown"]) || false
  end

  def ability_keys
    declaration["abilities"]["keys"]
  end

  def trait_keys
    declaration["traits"].pluck("key")
  end

  # As kept with the item (InventoryItem#sentience)
  def to_h
    { "abilities" => abilities, "traits" => traits, "notes" => notes, "shown" => shown }.compact
  end

  private

  def abilities_in_range
    return if ability_keys.all? { |key| ABILITY_RANGE.cover?(abilities[key]) }

    errors.add(:abilities, :out_of_range, minimum: ABILITY_RANGE.min, maximum: ABILITY_RANGE.max)
  end

  def traits_from_their_tables
    declaration["traits"].each do |trait|
      next if trait["entries"].pluck("label").include?(traits[trait["key"]])

      errors.add(:traits, :not_on_table, trait: trait["label"])
    end
  end
end
