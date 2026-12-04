# What the game master may ask as a roll at a table: the fields of the sheet of a character whose type gives a
# modifier to roll (FieldTypes: an ability, a bonus row like a skill or a saving throw), grouped by the section the
# template gives them, in its words; rolled on the die of the checks the template declares (dice_rolls.checks). A
# template without that die offers only free dice (decision of 4 December: nothing of a game written here)
class RollRequestChoices
  Group = Data.define(:section, :fields)

  def initialize(game_table)
    @game_table = game_table
  end

  # The die of the checks, nil when the template declares none
  def sides
    @game_table.dice_rolls.dig("checks", "sides")
  end

  def groups
    return [] if sides.nil?

    rollable_fields.group_by { |field| field["section"] }.map { |section, fields| Group.new(section:, fields:) }
  end

  def field(key)
    rollable_fields.find { |field| field["key"] == key } if sides
  end

  # The ability a field is based on (a skill on Wisdom), to name it beside its label; nil for an ability itself
  def based_on(field)
    @game_table.character_sheet_fields.find { |candidate| candidate["key"] == field["based_on"] } if field["based_on"]
  end

  private

  def rollable_fields
    @rollable_fields ||= @game_table.character_sheet_fields.select { |field| FieldTypes.of(field).rollable? }
  end
end
