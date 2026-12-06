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

  # The name of a field in the window: the field it is based on, when its label already says it and no other field of
  # its group is based on it (« Sauvegarde de Dextérité » under « Jets de sauvegarde » reads « Dextérité », Anthony's
  # request: the row above says it is a saving throw); its own label otherwise (« Acrobaties »). Words of the template
  # only, in any language (« Dexterity saving throw »)
  def shown_label(field, group)
    base = based_on(field)
    return field["label"] unless base && field["label"].downcase.include?(base["label"].downcase)
    return field["label"] if group.fields.many? { |other| other["based_on"] == field["based_on"] }

    base["label"]
  end

  private

  def rollable_fields
    @rollable_fields ||= @game_table.character_sheet_fields.select { |field| FieldTypes.of(field).rollable? }
  end
end
